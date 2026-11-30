// Command bondd implements the NetFuse Multipath Data Plane (ARCH §§8.3-8.4, Prompts 18-20).
// Supports UDP (primary, default :51820) and length-prefixed TCP/443 fallback ("compatibility mode"),
// SessionID-based path roaming, shared anti-replay, adaptive reorder buffer, and return-path ECF/WRR scheduling.
package main

import (
	"context"
	"encoding/binary"
	"errors"
	"io"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"

	"github.com/netfuse/server/internal/metrics"
	"github.com/netfuse/server/internal/proto"
	"github.com/netfuse/server/internal/sched"
	"github.com/netfuse/server/internal/session"
)

// TunDevice abstracts the Linux TUN interface so bondd runs in production and in unit tests.
type TunDevice interface {
	ReadPacket(buf []byte) (int, error)
	WritePacket(pkt []byte) error
	Close() error
}

// MemoryTun is an in-memory TUN seam used for tests and non-Linux hosts.
type MemoryTun struct {
	Incoming chan []byte // client -> TUN -> internet
	Outgoing chan []byte // internet -> TUN -> client
	closed   chan struct{}
	once     sync.Once
}

func NewMemoryTun(capSize int) *MemoryTun {
	return &MemoryTun{
		Incoming: make(chan []byte, capSize),
		Outgoing: make(chan []byte, capSize),
		closed:   make(chan struct{}),
	}
}

func (t *MemoryTun) ReadPacket(buf []byte) (int, error) {
	select {
	case <-t.closed:
		return 0, io.EOF
	case pkt := <-t.Outgoing:
		n := copy(buf, pkt)
		return n, nil
	}
}

func (t *MemoryTun) WritePacket(pkt []byte) error {
	cp := append([]byte(nil), pkt...)
	select {
	case <-t.closed:
		return io.EOF
	case t.Incoming <- cp:
		return nil
	default:
		return nil
	}
}

func (t *MemoryTun) Close() error {
	t.once.Do(func() { close(t.closed) })
	return nil
}

// BondEngine wires UDP + TCP fallback sockets, Session Manager, Scheduler, and TUN.
type BondEngine struct {
	sessions *session.Manager
	sched    sched.Scheduler
	metrics  *metrics.Registry
	tun      TunDevice
	logger   *slog.Logger
}

func NewBondEngine(mgr *session.Manager, sc sched.Scheduler, reg *metrics.Registry, tun TunDevice, logger *slog.Logger) *BondEngine {
	if sc == nil {
		sc = &sched.ECFScheduler{}
	}
	if logger == nil {
		logger = slog.New(slog.NewJSONHandler(os.Stdout, nil))
	}
	return &BondEngine{
		sessions: mgr,
		sched:    sc,
		metrics:  reg,
		tun:      tun,
		logger:   logger,
	}
}

// HandleDatagram processes one outer encrypted NetFuse frame from UDP or TCP fallback.
// Unauthenticated, unknown-session, or replayed packets are dropped SILENTLY (ARCH §13).
func (e *BondEngine) HandleDatagram(frame []byte, src net.Addr, reply func([]byte) error, now time.Time) {
	if e.metrics != nil {
		e.metrics.PacketsIn.Add(1)
	}
	hdr, err := proto.ParseHeader(frame)
	if err != nil {
		if e.metrics != nil {
			e.metrics.PacketsAuthDropped.Add(1)
		}
		return
	}
	sess := e.sessions.LookupByNum(hdr.SessionID)
	if sess == nil {
		if e.metrics != nil {
			e.metrics.PacketsAuthDropped.Add(1)
		}
		return
	}
	// Anti-replay check BEFORE AEAD decryption (read-only)
	if sess.Replay.Seen(hdr.PacketNumber) {
		if e.metrics != nil {
			e.metrics.PacketsReplayDrop.Add(1)
		}
		return
	}
	// Dual-epoch AEAD authentication & decryption
	authHdr, payload, err := sess.OpenFrame(frame, now)
	if err != nil {
		if e.metrics != nil {
			e.metrics.PacketsAuthDropped.Add(1)
		}
		return
	}
	// Mark packet number ONLY after Poly1305 tag verification passes
	sess.Replay.Mark(authHdr.PacketNumber)
	// Learn/update latest authenticated endpoint for this PathID (NAT roaming)
	sess.TouchPath(authHdr.PathID, src, reply, now)
	sess.RecordPathReceived(authHdr.PathID, len(frame))

	switch authHdr.Type {
	case proto.TypeProbe:
		if len(payload) >= 9 {
			role := sched.RoleAggregate
			switch payload[8] {
			case 1:
				role = sched.RoleBackupOnly
			case 2:
				role = sched.RoleDisabled
			}
			unmetered := authHdr.PathID == 1
			var estBps float64
			var rttMs float64
			if len(payload) >= 16 {
				unmetered = (payload[9] & 0x01) != 0
				downMbpsX10 := binary.BigEndian.Uint32(payload[10:14])
				if downMbpsX10 > 0 {
					estBps = float64(downMbpsX10) * 100_000.0
				}
				rttVal := binary.BigEndian.Uint16(payload[14:16])
				if rttVal > 0 {
					rttMs = float64(rttVal)
				}
			}
			sess.SetPathMetrics(authHdr.PathID, role, unmetered, estBps, rttMs)
		}
		// Reply PROBE_ACK carrying original 8-byte client timestamp + 8-byte server receive timestamp
		tsLen := len(payload)
		if tsLen > 8 {
			tsLen = 8
		}
		ackPayload := make([]byte, tsLen+8)
		copy(ackPayload, payload[:tsLen])
		binary.BigEndian.PutUint64(ackPayload[tsLen:], uint64(now.UnixMilli()))
		ackFrame, err := sess.SealReturn(proto.TypeProbeAck, authHdr.PathID, ackPayload)
		if err == nil && reply != nil {
			if sendErr := reply(ackFrame); sendErr == nil {
				sess.RecordPathSent(authHdr.PathID, len(ackFrame), now)
				if e.metrics != nil {
					e.metrics.PacketsOut.Add(1)
				}
			}
		}
	case proto.TypeData:
		before := sess.Reorder.LateDrops()
		sess.Reorder.OnPacket(authHdr.PacketNumber, payload, now)
		if after := sess.Reorder.LateDrops(); after > before && e.metrics != nil {
			e.metrics.ReorderLateDrops.Add(after - before)
		}
	case proto.TypeClose:
		e.sessions.Delete(sess.ID)
	}
}

// ForwardReturnPacket encrypts an inner IPv4 packet from TUN and sends it over the scheduled path.
func (e *BondEngine) ForwardReturnPacket(innerIPv4 []byte, now time.Time) error {
	if len(innerIPv4) < 20 || (innerIPv4[0]>>4) != 4 {
		return nil // IPv4-only inner routing (IPv6 dropped cleanly per ADR-0003)
	}
	dstIP := net.IP(innerIPv4[16:20])
	sess := e.sessions.LookupByInnerIP(dstIP)
	if sess == nil {
		return nil
	}
	paths, senders := sess.SnapshotPaths(now)
	chosen := e.sched.Choose(paths, len(innerIPv4))
	if chosen == nil {
		return nil
	}
	send := senders[chosen.PathID]
	if send == nil {
		return nil
	}
	frame, err := sess.SealReturn(proto.TypeData, chosen.PathID, innerIPv4)
	if err != nil {
		return err
	}
	if err := send(frame); err != nil {
		return err
	}
	sess.RecordPathSent(chosen.PathID, len(innerIPv4), now)
	if e.metrics != nil {
		e.metrics.PacketsOut.Add(1)
	}
	return nil
}

// ServeUDP runs the UDP packet receive loop until ctx is canceled.
func (e *BondEngine) ServeUDP(ctx context.Context, pc net.PacketConn) error {
	go func() {
		<-ctx.Done()
		_ = pc.Close()
	}()
	buf := make([]byte, 2048)
	for {
		n, src, err := pc.ReadFrom(buf)
		if err != nil {
			if ctx.Err() != nil || errors.Is(err, net.ErrClosed) {
				return nil
			}
			continue
		}
		pkt := append([]byte(nil), buf[:n]...)
		remote := src
		e.HandleDatagram(pkt, remote, func(out []byte) error {
			_, werr := pc.WriteTo(out, remote)
			return werr
		}, time.Now())
	}
}

// ServeTCPFallback accepts length-prefixed (2-byte BE) NetFuse frames on TCP/443 (Prompt 20 Task 2).
func (e *BondEngine) ServeTCPFallback(ctx context.Context, ln net.Listener) error {
	go func() {
		<-ctx.Done()
		_ = ln.Close()
	}()
	for {
		conn, err := ln.Accept()
		if err != nil {
			if ctx.Err() != nil || errors.Is(err, net.ErrClosed) {
				return nil
			}
			continue
		}
		go e.handleTCPConn(ctx, conn)
	}
}

func (e *BondEngine) handleTCPConn(ctx context.Context, conn net.Conn) {
	defer conn.Close()
	var writeMu sync.Mutex
	reply := func(out []byte) error {
		if len(out) > 65535 {
			return proto.ErrMalformedFrame
		}
		framed := make([]byte, 2+len(out))
		binary.BigEndian.PutUint16(framed[:2], uint16(len(out)))
		copy(framed[2:], out)
		writeMu.Lock()
		defer writeMu.Unlock()
		_, err := conn.Write(framed)
		return err
	}

	lenBuf := make([]byte, 2)
	for {
		if ctx.Err() != nil {
			return
		}
		if _, err := io.ReadFull(conn, lenBuf); err != nil {
			return
		}
		frameLen := int(binary.BigEndian.Uint16(lenBuf))
		if frameLen < proto.HeaderLen+proto.TagLen || frameLen > 4096 {
			return
		}
		frame := make([]byte, frameLen)
		if _, err := io.ReadFull(conn, frame); err != nil {
			return
		}
		if e.metrics != nil {
			e.metrics.TCPFallbackFrames.Add(1)
		}
		e.HandleDatagram(frame, conn.RemoteAddr(), reply, time.Now())
	}
}

// RunTunReturnLoop reads packets from TUN and forwards them over the multipath scheduler.
func (e *BondEngine) RunTunReturnLoop(ctx context.Context) {
	buf := make([]byte, 2048)
	for {
		if ctx.Err() != nil {
			return
		}
		n, err := e.tun.ReadPacket(buf)
		if err != nil {
			return
		}
		_ = e.ForwardReturnPacket(buf[:n], time.Now())
	}
}

// RunReorderTicker flushes expired reorder entries every 10 ms (Prompt 19).
func (e *BondEngine) RunReorderTicker(ctx context.Context) {
	t := time.NewTicker(10 * time.Millisecond)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case now := <-t.C:
			e.sessions.TickAll(now)
		}
	}
}

func main() {
	udpAddr := os.Getenv("NF_UDP_ADDR")
	if udpAddr == "" {
		udpAddr = ":51820"
	}
	tcpAddr := os.Getenv("NF_TCP_ADDR")
	if tcpAddr == "" {
		tcpAddr = ":8443"
	}
	metricsAddr := os.Getenv("NF_METRICS_ADDR")
	if metricsAddr == "" {
		metricsAddr = "127.0.0.1:9102"
	}

	tunName := os.Getenv("NF_TUN_DEVICE")
	tunCIDR := os.Getenv("NF_TUN_CIDR")
	if tunCIDR == "" {
		tunCIDR = "10.8.0.1/16"
	}
	internalAddr := os.Getenv("NF_INTERNAL_ADDR")

	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	reg := &metrics.Registry{}
	var tun TunDevice
	if tunName != "" {
		linuxTun, err := OpenLinuxTun(tunName, tunCIDR, 1280)
		if err != nil {
			logger.Error("linux_tun_open_failed", "device", tunName, "cidr", tunCIDR, "err", err.Error())
			os.Exit(1)
		}
		tun = linuxTun
		logger.Info("linux_tun_ready", "device", tunName, "cidr", tunCIDR)
	} else {
		tun = NewMemoryTun(1024)
	}
	defer tun.Close()

	mgr := session.NewManager(reg, func(_ *session.Session, pkt []byte) {
		_ = tun.WritePacket(pkt)
	})
	var sc sched.Scheduler = &sched.ECFScheduler{}
	if os.Getenv("NF_SCHEDULER") == "v1_wrr" {
		sc = &sched.WRRScheduler{}
	}
	engine := NewBondEngine(mgr, sc, reg, tun, logger)

	pc, err := net.ListenPacket("udp", udpAddr)
	if err != nil {
		logger.Error("udp_listen_failed", "addr", udpAddr, "err", err.Error())
		os.Exit(1)
	}
	ln, err := net.Listen("tcp", tcpAddr)
	if err != nil {
		logger.Error("tcp_fallback_listen_failed", "addr", tcpAddr, "err", err.Error())
		os.Exit(1)
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	go engine.RunReorderTicker(ctx)
	go engine.RunTunReturnLoop(ctx)
	go func() { _ = engine.ServeTCPFallback(ctx, ln) }()
	go func() {
		mux := http.NewServeMux()
		mux.Handle("GET /metrics", reg)
		_ = http.ListenAndServe(metricsAddr, mux)
	}()
	if internalAddr != "" {
		ctrlMux := NewInternalControlMux(mgr, logger)
		ctrlSrv := &http.Server{Addr: internalAddr, Handler: ctrlMux}
		go func() {
			<-ctx.Done()
			_ = ctrlSrv.Close()
		}()
		go func() {
			logger.Info("bondd_internal_control_listening", "addr", internalAddr)
			if err := ctrlSrv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
				logger.Error("bondd_internal_control_failed", "addr", internalAddr, "err", err.Error())
			}
		}()
	}

	logger.Info("netfuse_bondd_started", "udp", udpAddr, "tcp_fallback", tcpAddr, "metrics", metricsAddr, "tun", tunName, "internal", internalAddr)
	_ = engine.ServeUDP(ctx, pc)
	logger.Info("netfuse_bondd_stopped")
}
