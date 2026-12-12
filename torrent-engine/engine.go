package torrentengine

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"

	"github.com/anacrolix/torrent"
	"github.com/anacrolix/torrent/metainfo"
	"github.com/anacrolix/torrent/storage"
	"github.com/anacrolix/utp"
)

// SocketBinder is implemented in Kotlin and binds Go socket FDs across Wi-Fi / Cellular / USB / BT
// via Network.bindSocket() using ParcelFileDescriptor.fromFd(fd), returning the chosen linkId.
type SocketBinder interface {
	BindFd(fd int32, isUdp bool) string
	BindFdToLink(fd int32, linkId string) bool
	ActiveLinks() string
	ResolveHost(host string) string
}

// EventListener receives JSON events ("metadataReady", "progress", "completed", "error", "log").
type EventListener interface {
	OnTorrentEvent(jobID string, eventJSON string)
}

type FileEntry struct {
	Index     int    `json:"index"`
	Path      string `json:"path"`
	SizeBytes int64  `json:"sizeBytes"`
	Selected  bool   `json:"selected"`
	IsVideo   bool   `json:"isVideo"`
}

type progressEvent struct {
	Type            string             `json:"type"`
	Title           string             `json:"title,omitempty"`
	TotalBytes      int64              `json:"totalBytes"`
	DownloadedBytes int64              `json:"downloadedBytes"`
	DownMbps        float64            `json:"downMbps"`
	UpMbps          float64            `json:"upMbps"`
	LinkRatesMbps   map[string]float64 `json:"linkRatesMbps,omitempty"`
	LinkBytes       map[string]int64   `json:"linkBytes,omitempty"`
	Files           []FileEntry        `json:"files,omitempty"`
	StreamURL       string             `json:"streamUrl,omitempty"`
	ErrorCode       string             `json:"errorCode,omitempty"`
	Message         string             `json:"message,omitempty"`
}

var (
	linkStatsMu   sync.Mutex
	linkRxTotal   = map[string]*atomic.Int64{}
	linkRxPrev    = map[string]int64{}
	linkRatesLast = map[string]float64{}
	linkActive    = map[string]*atomic.Int64{}

	utpPoolMu sync.Mutex
	utpPool   = map[string]*utp.Socket{}
)

func recordLinkRx(linkID string, n int) {
	if linkID == "" || n <= 0 {
		return
	}
	linkStatsMu.Lock()
	ctr := linkRxTotal[linkID]
	if ctr == nil {
		ctr = &atomic.Int64{}
		linkRxTotal[linkID] = ctr
	}
	linkStatsMu.Unlock()
	ctr.Add(int64(n))
}

func linkLoadCounter(linkID string) *atomic.Int64 {
	linkStatsMu.Lock()
	ctr := linkActive[linkID]
	if ctr == nil {
		ctr = &atomic.Int64{}
		linkActive[linkID] = ctr
	}
	linkStatsMu.Unlock()
	return ctr
}

func reserveLink(linkID string) {
	if linkID == "" {
		return
	}
	linkLoadCounter(linkID).Add(1)
}

func releaseLink(linkID string) {
	if linkID == "" {
		return
	}
	ctr := linkLoadCounter(linkID)
	for {
		cur := ctr.Load()
		if cur <= 0 || ctr.CompareAndSwap(cur, cur-1) {
			return
		}
	}
}

func getLinkLoad(linkID string) int64 {
	if linkID == "" {
		return 0
	}
	return linkLoadCounter(linkID).Load()
}

func getOrCreateUtpSocket(binder SocketBinder, linkID string, udpNet string) (*utp.Socket, error) {
	if binder == nil || linkID == "" {
		return nil, errors.New("missing binder or linkId")
	}
	key := linkID + "|" + udpNet
	utpPoolMu.Lock()
	if sock, ok := utpPool[key]; ok && sock != nil && sock.ReadErr == nil {
		utpPoolMu.Unlock()
		return sock, nil
	} else if ok && sock != nil {
		_ = sock.CloseNow()
		delete(utpPool, key)
	}
	utpPoolMu.Unlock()

	bindAddr := "0.0.0.0:0"
	if udpNet == "udp6" {
		bindAddr = "[::]:0"
	}
	var bindErr error
	lc := net.ListenConfig{
		Control: func(netw, address string, c syscall.RawConn) error {
			_ = c.Control(func(fd uintptr) {
				if !binder.BindFdToLink(int32(fd), linkID) {
					bindErr = errors.New("bind failed")
				}
			})
			return bindErr
		},
	}
	pc, err := lc.ListenPacket(context.Background(), udpNet, bindAddr)
	if err != nil {
		return nil, err
	}
	if uc, ok := pc.(*net.UDPConn); ok {
		_ = uc.SetReadBuffer(2 * 1024 * 1024)
		_ = uc.SetWriteBuffer(1024 * 1024)
	}
	sock, err := utp.NewSocketFromPacketConn(pc)
	if err != nil {
		_ = pc.Close()
		return nil, err
	}
	utpPoolMu.Lock()
	if existing, ok := utpPool[key]; ok && existing != nil && existing.ReadErr == nil {
		utpPoolMu.Unlock()
		_ = sock.CloseNow()
		return existing, nil
	}
	utpPool[key] = sock
	utpPoolMu.Unlock()
	return sock, nil
}

func closeAllUtpSockets() {
	utpPoolMu.Lock()
	defer utpPoolMu.Unlock()
	for k, sock := range utpPool {
		if sock != nil {
			_ = sock.CloseNow()
		}
		delete(utpPool, k)
	}
}

type trackedConn struct {
	net.Conn
	linkID    string
	closeOnce sync.Once
	tracked   bool
}

func (c *trackedConn) Read(p []byte) (int, error) {
	n, err := c.Conn.Read(p)
	if n > 0 {
		recordLinkRx(c.linkID, n)
	}
	return n, err
}

func (c *trackedConn) Close() error {
	c.closeOnce.Do(func() {
		if c.tracked {
			releaseLink(c.linkID)
		}
	})
	return c.Conn.Close()
}

type trackedPacketConn struct {
	net.PacketConn
	linkID string
}

func (c *trackedPacketConn) ReadFrom(p []byte) (int, net.Addr, error) {
	n, addr, err := c.PacketConn.ReadFrom(p)
	if n > 0 {
		recordLinkRx(c.linkID, n)
	}
	return n, addr, err
}

type boundDialer struct {
	network  string
	binder   SocketBinder
	allowUtp bool
	counter  atomic.Uint64
}

func (d *boundDialer) DialerNetwork() string {
	return d.network
}

func (d *boundDialer) activeLinkList() []string {
	if d.binder == nil {
		return nil
	}
	raw := strings.TrimSpace(d.binder.ActiveLinks())
	if raw == "" {
		return nil
	}
	var out []string
	for _, part := range strings.Split(raw, ",") {
		p := strings.TrimSpace(part)
		if p != "" {
			out = append(out, p)
		}
	}
	return out
}

func (d *boundDialer) orderLinksLeastLoaded(links []string) []string {
	if len(links) <= 1 {
		return links
	}
	startIdx := int(d.counter.Add(1)-1) % len(links)
	ordered := make([]string, len(links))
	for i := range links {
		ordered[i] = links[(startIdx+i)%len(links)]
	}
	// Insertion sort by active+inflight load (stable preserves round-robin tie-break).
	for i := 1; i < len(ordered); i++ {
		cur := ordered[i]
		curLoad := getLinkLoad(cur)
		j := i - 1
		for j >= 0 && getLinkLoad(ordered[j]) > curLoad {
			ordered[j+1] = ordered[j]
			j--
		}
		ordered[j+1] = cur
	}
	return ordered
}

func (d *boundDialer) dialTcpSingle(ctx context.Context, addr string, targetLink string) (net.Conn, string, error) {
	resolvedAddr := resolveHostPortIfNeeded(d.binder, addr)
	var chosenLink string
	var bindErr error
	nd := &net.Dialer{
		Timeout: 3 * time.Second,
		Control: func(network, address string, c syscall.RawConn) error {
			if d.binder == nil {
				return nil
			}
			isUDP := strings.HasPrefix(network, "udp")
			_ = c.Control(func(fd uintptr) {
				if targetLink != "" {
					if d.binder.BindFdToLink(int32(fd), targetLink) {
						chosenLink = targetLink
					} else {
						bindErr = errors.New("bind failed")
					}
				} else {
					chosenLink = d.binder.BindFd(int32(fd), isUDP)
				}
			})
			return bindErr
		},
	}
	conn, err := nd.DialContext(ctx, d.network, resolvedAddr)
	if err != nil {
		return nil, "", err
	}
	if tc, ok := conn.(*net.TCPConn); ok {
		_ = tc.SetNoDelay(true)
		_ = tc.SetReadBuffer(2 * 1024 * 1024)
	}
	return conn, chosenLink, nil
}

func (d *boundDialer) dialUtpSingle(ctx context.Context, addr string, targetLink string) (net.Conn, error) {
	resolvedAddr := resolveHostPortIfNeeded(d.binder, addr)
	host, _, err := net.SplitHostPort(resolvedAddr)
	if err != nil {
		return nil, err
	}
	udpNet := "udp4"
	if ip := net.ParseIP(host); ip != nil && ip.To4() == nil {
		udpNet = "udp6"
	}
	sock, err := getOrCreateUtpSocket(d.binder, targetLink, udpNet)
	if err != nil {
		return nil, err
	}
	return sock.DialContext(ctx, udpNet, resolvedAddr)
}

func (d *boundDialer) dialLinkTcpAndUtp(ctx context.Context, addr string, targetLink string) (net.Conn, string, error) {
	if !d.allowUtp || targetLink == "" || d.binder == nil {
		return d.dialTcpSingle(ctx, addr, targetLink)
	}
	type dialOut struct {
		conn net.Conn
		link string
		err  error
	}
	raceCtx, cancel := context.WithCancel(ctx)
	defer cancel()
	ch := make(chan dialOut, 2)
	go func() {
		c, l, e := d.dialTcpSingle(raceCtx, addr, targetLink)
		ch <- dialOut{conn: c, link: l, err: e}
	}()
	go func() {
		c, e := d.dialUtpSingle(raceCtx, addr, targetLink)
		ch <- dialOut{conn: c, link: targetLink, err: e}
	}()
	var lastErr error
	for i := 0; i < 2; i++ {
		res := <-ch
		if res.err == nil && res.conn != nil {
			cancel()
			go func(rem int) {
				for k := 0; k < rem; k++ {
					extra := <-ch
					if extra.conn != nil {
						_ = extra.conn.Close()
					}
				}
			}(1 - i)
			return res.conn, res.link, nil
		}
		lastErr = res.err
	}
	return nil, "", lastErr
}

func (d *boundDialer) Dial(ctx context.Context, addr string) (net.Conn, error) {
	links := d.orderLinksLeastLoaded(d.activeLinkList())
	if len(links) <= 1 {
		target := ""
		if len(links) == 1 {
			target = links[0]
			reserveLink(target)
		}
		conn, linkID, err := d.dialLinkTcpAndUtp(ctx, addr, target)
		if err != nil {
			if target != "" {
				releaseLink(target)
			}
			return nil, err
		}
		if target != "" && linkID == "" {
			linkID = target
		}
		return &trackedConn{Conn: conn, linkID: linkID, tracked: target != ""}, nil
	}
	var lastErr error
	for idx, candidate := range links {
		if ctx.Err() != nil {
			return nil, ctx.Err()
		}
		reserveLink(candidate)
		attemptCtx := ctx
		var cancel context.CancelFunc
		if idx < len(links)-1 {
			attemptCtx, cancel = context.WithTimeout(ctx, 2500*time.Millisecond)
		}
		conn, linkID, err := d.dialLinkTcpAndUtp(attemptCtx, addr, candidate)
		if cancel != nil {
			cancel()
		}
		if err == nil && conn != nil {
			if linkID == "" {
				linkID = candidate
			}
			return &trackedConn{Conn: conn, linkID: linkID, tracked: true}, nil
		}
		releaseLink(candidate)
		lastErr = err
	}
	return nil, lastErr
}

func resolveHostPortIfNeeded(binder SocketBinder, addr string) string {
	host, port, err := net.SplitHostPort(addr)
	if err != nil || host == "" || net.ParseIP(host) != nil || binder == nil {
		return addr
	}
	raw := strings.TrimSpace(binder.ResolveHost(host))
	if raw == "" {
		return addr
	}
	firstIP := strings.TrimSpace(strings.Split(raw, ",")[0])
	if firstIP == "" {
		return addr
	}
	return net.JoinHostPort(firstIP, port)
}

func installAndroidDnsResolver(binder SocketBinder) {
	net.DefaultResolver = &net.Resolver{
		PreferGo: true,
		Dial: func(ctx context.Context, network, address string) (net.Conn, error) {
			nd := &net.Dialer{
				Timeout: 4 * time.Second,
				Control: func(netw, addr string, c syscall.RawConn) error {
					if binder != nil {
						_ = c.Control(func(fd uintptr) {
							binder.BindFd(int32(fd), true)
						})
					}
					return nil
				},
			}
			// Android lacks /etc/resolv.conf; route Go DNS queries directly via bound Android socket.
			conn, err := nd.DialContext(ctx, "udp", "1.1.1.1:53")
			if err != nil {
				return nd.DialContext(ctx, "udp", "8.8.8.8:53")
			}
			return conn, nil
		},
	}
}

type torrentJob struct {
	id             string
	tor            *torrent.Torrent
	streamOnly     bool
	seedOnWifi     bool
	paused         bool
	selected       map[int]bool
	lastRead       int64
	lastUsefulRead int64
	lastTick       time.Time
	mu             sync.Mutex
}

var (
	engineMu   sync.Mutex
	client     *torrent.Client
	httpSrv    *http.Server
	baseURL    string
	dataRoot   string
	evtList    EventListener
	sockBinder SocketBinder
	jobs       = map[string]*torrentJob{}
	stopCh     chan struct{}
)

// StartEngine initializes the shared anacrolix/torrent client and local HTTP range server.
func StartEngine(dataDir string, binder SocketBinder, listener EventListener) (string, error) {
	engineMu.Lock()
	if client != nil && baseURL != "" {
		sockBinder = binder
		evtList = listener
		retURL := baseURL
		engineMu.Unlock()
		installAndroidDnsResolver(binder)
		return retURL, nil
	}

	if err := os.MkdirAll(dataDir, 0o755); err != nil {
		engineMu.Unlock()
		return "", err
	}
	dataRoot = dataDir
	sockBinder = binder
	evtList = listener
	installAndroidDnsResolver(binder)

	cfg := torrent.NewDefaultClientConfig()
	cfg.DataDir = dataDir
	cfg.DefaultStorage = storage.NewFileOpts(storage.NewFileClientOpts{
		ClientBaseDir:   dataDir,
		PieceCompletion: storage.NewMapPieceCompletion(),
	})
	cfg.NoDefaultPortForwarding = true
	cfg.DisableTCP = true
	cfg.DisableUTP = true
	cfg.Seed = false
	cfg.NoUpload = false
	cfg.ListenPort = 0
	cfg.DisableIPv6 = false
	cfg.DisableTrackers = false
	cfg.DisablePEX = false
	cfg.NoDHT = false
	cfg.EstablishedConnsPerTorrent = 160
	cfg.HalfOpenConnsPerTorrent = 80
	cfg.TotalHalfOpenConns = 240
	cfg.TorrentPeersHighWater = 600
	cfg.TorrentPeersLowWater = 100
	cfg.MaxAllocPeerRequestDataPerConn = 4 * 1024 * 1024
	cfg.PieceHashersPerTorrent = 4
	cfg.HTTPDialContext = func(ctx context.Context, network, addr string) (net.Conn, error) {
		return (&boundDialer{network: network, binder: sockBinder}).Dial(ctx, addr)
	}
	cfg.TrackerDialContext = cfg.HTTPDialContext
	cfg.LookupTrackerIp = func(u *url.URL) ([]net.IP, error) {
		if u == nil || sockBinder == nil {
			return nil, errors.New("no binder")
		}
		raw := strings.TrimSpace(sockBinder.ResolveHost(u.Hostname()))
		if raw == "" {
			return nil, fmt.Errorf("resolve empty for %s", u.Hostname())
		}
		var ips []net.IP
		for _, part := range strings.Split(raw, ",") {
			if ip := net.ParseIP(strings.TrimSpace(part)); ip != nil {
				ips = append(ips, ip)
			}
		}
		if len(ips) == 0 {
			return nil, fmt.Errorf("no valid ips for %s", u.Hostname())
		}
		return ips, nil
	}
	cfg.TrackerListenPacket = func(network, addr string) (net.PacketConn, error) {
		var chosenLink string
		lc := net.ListenConfig{
			Control: func(netw, address string, c syscall.RawConn) error {
				if sockBinder == nil {
					return nil
				}
				_ = c.Control(func(fd uintptr) {
					chosenLink = sockBinder.BindFd(int32(fd), true)
				})
				return nil
			},
		}
		pc, err := lc.ListenPacket(context.Background(), network, addr)
		if err != nil {
			return nil, err
		}
		return &trackedPacketConn{PacketConn: pc, linkID: chosenLink}, nil
	}

	cl, err := torrent.NewClient(cfg)
	if err != nil {
		engineMu.Unlock()
		return "", err
	}
	cl.AddDialer(&boundDialer{network: "tcp", binder: binder, allowUtp: true})
	client = cl

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		cl.Close()
		client = nil
		engineMu.Unlock()
		return "", err
	}
	retURL := "http://" + ln.Addr().String()
	baseURL = retURL
	httpSrv = &http.Server{
		Handler: newRangeStreamHandler(lookupStreamReader),
	}
	go func() {
		_ = httpSrv.Serve(ln)
	}()

	stopCh = make(chan struct{})
	go telemetryLoop(stopCh)
	engineMu.Unlock()

	emitEvent("_engine", progressEvent{
		Type:    "log",
		Message: "Torrent engine started at " + retURL,
	})
	return retURL, nil
}

func StopEngine() {
	engineMu.Lock()
	defer engineMu.Unlock()

	if stopCh != nil {
		close(stopCh)
		stopCh = nil
	}
	if httpSrv != nil {
		_ = httpSrv.Close()
		httpSrv = nil
	}
	if client != nil {
		client.Close()
		client = nil
	}
	closeAllUtpSockets()
	jobs = map[string]*torrentJob{}
	baseURL = ""
}

func AddMagnetOrBytes(jobID string, magnetURI string, torrentBytes []byte, streamOnly bool) error {
	engineMu.Lock()
	cl := client
	engineMu.Unlock()
	if cl == nil {
		return errors.New("torrent engine not started")
	}

	var tor *torrent.Torrent
	var err error
	if len(torrentBytes) > 0 {
		mi, parseErr := metainfo.Load(bytes.NewReader(torrentBytes))
		if parseErr != nil {
			return parseErr
		}
		tor, err = cl.AddTorrent(mi)
	} else if strings.HasPrefix(strings.ToLower(strings.TrimSpace(magnetURI)), "magnet:") {
		tor, err = cl.AddMagnet(strings.TrimSpace(magnetURI))
	} else if magnetURI != "" {
		tor, err = cl.AddTorrentFromFile(magnetURI)
	} else {
		return errors.New("empty torrent source")
	}
	if err != nil {
		return err
	}

	j := &torrentJob{
		id:         jobID,
		tor:        tor,
		streamOnly: streamOnly,
		selected:   map[int]bool{},
		lastTick:   time.Now(),
	}
	engineMu.Lock()
	jobs[jobID] = j
	engineMu.Unlock()

	emitEvent(jobID, progressEvent{
		Type:    "log",
		Message: fmt.Sprintf("Added torrent ih=%s, resolving metadata", tor.InfoHash().HexString()),
	})
	go awaitMetadataAndNotify(j)
	return nil
}

func awaitMetadataAndNotify(j *torrentJob) {
	ctx, cancel := context.WithTimeout(context.Background(), 90*time.Second)
	defer cancel()
	select {
	case <-j.tor.GotInfo():
	case <-ctx.Done():
		st := j.tor.Stats()
		emitEvent(j.id, progressEvent{
			Type:      "error",
			ErrorCode: "BST-003",
			Message:   fmt.Sprintf("metadata timeout (activePeers=%d, totalPeers=%d)", st.ActivePeers, st.TotalPeers),
		})
		return
	}

	files := buildFileEntries(j)
	for _, f := range j.tor.Files() {
		f.SetPriority(torrent.PiecePriorityNone)
	}

	emitEvent(j.id, progressEvent{
		Type:       "metadataReady",
		Title:      j.tor.Name(),
		TotalBytes: j.tor.Length(),
		Files:      files,
		Message:    fmt.Sprintf("metadata ready: %d file(s)", len(files)),
	})
}

func ListFilesJson(jobID string) (string, error) {
	engineMu.Lock()
	j := jobs[jobID]
	engineMu.Unlock()
	if j == nil || j.tor.Info() == nil {
		return "[]", nil
	}
	raw, err := json.Marshal(buildFileEntries(j))
	return string(raw), err
}

func SelectFilesJson(jobID string, indicesJSON string, startStream bool) error {
	engineMu.Lock()
	j := jobs[jobID]
	urlBase := baseURL
	engineMu.Unlock()
	if j == nil {
		return errors.New("job not found")
	}
	if j.tor.Info() == nil {
		return errors.New("metadata not ready")
	}

	var indices []int
	if err := json.Unmarshal([]byte(indicesJSON), &indices); err != nil {
		return err
	}
	selSet := map[int]bool{}
	for _, idx := range indices {
		selSet[idx] = true
	}
	j.mu.Lock()
	j.selected = selSet
	j.paused = false
	j.mu.Unlock()

	torFiles := j.tor.Files()
	var totalSel int64
	streamIdx := -1
	var maxVidSize int64 = -1

	for i, f := range torFiles {
		if selSet[i] {
			f.SetPriority(torrent.PiecePriorityNormal)
			totalSel += f.Length()
			if isVideoFilename(f.DisplayPath()) && f.Length() > maxVidSize {
				maxVidSize = f.Length()
				streamIdx = i
			}
			if streamIdx == -1 {
				streamIdx = i
			}
		} else {
			f.SetPriority(torrent.PiecePriorityNone)
		}
	}

	if startStream && streamIdx >= 0 && streamIdx < len(torFiles) {
		prioritizeForStreaming(j.tor, torFiles[streamIdx])
	}

	sURL := ""
	if startStream && streamIdx >= 0 && urlBase != "" {
		sURL = fmt.Sprintf("%s/stream/%s/%d", urlBase, jobID, streamIdx)
	}
	emitEvent(jobID, progressEvent{
		Type:       "progress",
		Title:      j.tor.Name(),
		TotalBytes: totalSel,
		StreamURL:  sURL,
		Files:      buildFileEntries(j),
	})
	return nil
}

func StreamUrl(jobID string, fileIndex int) (string, error) {
	engineMu.Lock()
	j := jobs[jobID]
	urlBase := baseURL
	engineMu.Unlock()
	if j == nil || urlBase == "" {
		return "", errors.New("stream unavailable")
	}
	return fmt.Sprintf("%s/stream/%s/%d", urlBase, jobID, fileIndex), nil
}

func SetSeedOnWifi(jobID string, enabled bool) {
	engineMu.Lock()
	j := jobs[jobID]
	engineMu.Unlock()
	if j == nil {
		return
	}
	j.mu.Lock()
	j.seedOnWifi = enabled
	j.mu.Unlock()
	if enabled {
		j.tor.AllowDataUpload()
	} else {
		j.tor.DisallowDataUpload()
	}
}

func PauseJob(jobID string) {
	engineMu.Lock()
	j := jobs[jobID]
	engineMu.Unlock()
	if j == nil {
		return
	}
	j.mu.Lock()
	j.paused = true
	j.mu.Unlock()
	j.tor.DisallowDataDownload()
	j.tor.DisallowDataUpload()
}

func ResumeJob(jobID string) {
	engineMu.Lock()
	j := jobs[jobID]
	engineMu.Unlock()
	if j == nil {
		return
	}
	j.mu.Lock()
	j.paused = false
	seed := j.seedOnWifi
	j.mu.Unlock()
	j.tor.AllowDataDownload()
	if seed {
		j.tor.AllowDataUpload()
	}
}

func RemoveJob(jobID string, deleteFiles bool) {
	engineMu.Lock()
	j := jobs[jobID]
	delete(jobs, jobID)
	root := dataRoot
	engineMu.Unlock()
	if j == nil {
		return
	}
	name := j.tor.Name()
	j.tor.Drop()
	if deleteFiles && name != "" && root != "" {
		_ = os.RemoveAll(filepath.Join(root, name))
	}
}

func prioritizeForStreaming(tor *torrent.Torrent, f *torrent.File) {
	info := tor.Info()
	if info == nil || info.PieceLength <= 0 {
		return
	}
	begin := f.BeginPieceIndex()
	end := f.EndPieceIndex()
	head, tail := computeMoovPriorityPieces(begin, end, info.PieceLength)
	for _, p := range head {
		if p >= 0 && p < tor.NumPieces() {
			tor.Piece(p).SetPriority(torrent.PiecePriorityNow)
		}
	}
	for _, p := range tail {
		if p >= 0 && p < tor.NumPieces() {
			tor.Piece(p).SetPriority(torrent.PiecePriorityNext)
		}
	}
}

func lookupStreamReader(jobID string, fileIndex int) (io.ReadSeeker, int64, string, bool) {
	engineMu.Lock()
	j := jobs[jobID]
	engineMu.Unlock()
	if j == nil || j.tor.Info() == nil {
		return nil, 0, "", false
	}
	files := j.tor.Files()
	if fileIndex < 0 || fileIndex >= len(files) {
		return nil, 0, "", false
	}
	f := files[fileIndex]
	r := f.NewReader()
	r.SetResponsive()
	r.SetReadaheadFunc(func(ctx torrent.ReadaheadContext) int64 {
		delta := ctx.CurrentPos - ctx.ContiguousReadStartPos
		if delta < 2*1024*1024 {
			return 6 * 1024 * 1024
		}
		if delta > 32*1024*1024 {
			return 32 * 1024 * 1024
		}
		return delta * 2
	})
	ctype := "application/octet-stream"
	lower := strings.ToLower(f.DisplayPath())
	switch {
	case strings.HasSuffix(lower, ".mp4"), strings.HasSuffix(lower, ".m4v"):
		ctype = "video/mp4"
	case strings.HasSuffix(lower, ".mkv"):
		ctype = "video/x-matroska"
	case strings.HasSuffix(lower, ".webm"):
		ctype = "video/webm"
	}
	return r, f.Length(), ctype, true
}

func snapshotPerLinkRates(dt float64) (map[string]float64, map[string]int64) {
	linkStatsMu.Lock()
	defer linkStatsMu.Unlock()
	rates := map[string]float64{}
	totals := map[string]int64{}
	for id, ctr := range linkRxTotal {
		cur := ctr.Load()
		prev := linkRxPrev[id]
		delta := cur - prev
		if delta < 0 {
			delta = 0
		}
		linkRxPrev[id] = cur
		inst := (float64(delta) * 8.0) / (dt * 1_000_000.0)
		smoothed := linkRatesLast[id]*0.4 + inst*0.6
		linkRatesLast[id] = smoothed
		if smoothed >= 0.01 {
			rates[id] = smoothed
		}
		if cur > 0 {
			totals[id] = cur
		}
	}
	return rates, totals
}

func telemetryLoop(stop <-chan struct{}) {
	ticker := time.NewTicker(500 * time.Millisecond)
	defer ticker.Stop()
	lastRateTick := time.Now()
	for {
		select {
		case <-stop:
			return
		case <-ticker.C:
			now := time.Now()
			rateDt := now.Sub(lastRateTick).Seconds()
			if rateDt <= 0.05 {
				rateDt = 0.5
			}
			lastRateTick = now

			engineMu.Lock()
			snapshot := make([]*torrentJob, 0, len(jobs))
			for _, j := range jobs {
				snapshot = append(snapshot, j)
			}
			engineMu.Unlock()

			rates, totals := snapshotPerLinkRates(rateDt)
			var trackedSum float64
			for _, v := range rates {
				trackedSum += v
			}

			type jobTick struct {
				job        *torrentJob
				completed  int64
				usefulMbps float64
				target     int64
				paused     bool
				seed       bool
			}
			ticks := make([]jobTick, 0, len(snapshot))
			var totalUsefulMbps float64
			for _, j := range snapshot {
				if j.tor.Info() == nil {
					continue
				}
				j.mu.Lock()
				paused := j.paused
				seed := j.seedOnWifi
				sel := j.selected
				dt := now.Sub(j.lastTick).Seconds()
				if dt <= 0.05 {
					dt = 0.5
				}
				completed := j.tor.BytesCompleted()
				stats := j.tor.Stats()
				usefulNow := stats.BytesReadUsefulData.Int64()
				deltaCompleted := completed - j.lastRead
				if deltaCompleted < 0 {
					deltaCompleted = 0
				}
				deltaUseful := usefulNow - j.lastUsefulRead
				if deltaUseful < 0 {
					deltaUseful = 0
				}
				j.lastRead = completed
				j.lastUsefulRead = usefulNow
				j.lastTick = now
				j.mu.Unlock()

				if paused {
					continue
				}
				var targetBytes int64
				if len(sel) == 0 {
					targetBytes = j.tor.Length()
				} else {
					for i, f := range j.tor.Files() {
						if sel[i] {
							targetBytes += f.Length()
						}
					}
				}
				usefulDelta := deltaUseful
				if deltaCompleted > usefulDelta && usefulDelta == 0 {
					usefulDelta = deltaCompleted
				}
				usefulMbps := (float64(usefulDelta) * 8.0) / (dt * 1_000_000.0)
				totalUsefulMbps += usefulMbps
				ticks = append(ticks, jobTick{
					job:        j,
					completed:  completed,
					usefulMbps: usefulMbps,
					target:     targetBytes,
					paused:     paused,
					seed:       seed,
				})
			}

			for _, jt := range ticks {
				jobRates := map[string]float64{}
				share := 1.0
				if len(ticks) > 1 {
					if totalUsefulMbps > 0.01 {
						share = jt.usefulMbps / totalUsefulMbps
					} else {
						share = 1.0 / float64(len(ticks))
					}
				}
				downMbps := trackedSum * share
				for k, v := range rates {
					scaled := v * share
					if scaled >= 0.01 {
						jobRates[k] = scaled
					}
				}
				if downMbps < 0.01 && jt.usefulMbps >= 0.01 {
					downMbps = jt.usefulMbps
					if sockBinder != nil {
						if rawLinks := strings.TrimSpace(sockBinder.ActiveLinks()); rawLinks != "" {
							parts := strings.Split(rawLinks, ",")
							var valid []string
							for _, part := range parts {
								p := strings.TrimSpace(part)
								if p != "" {
									valid = append(valid, p)
								}
							}
							if len(valid) > 0 {
								per := downMbps / float64(len(valid))
								for _, l := range valid {
									jobRates[l] = per
								}
							}
						}
					}
				}
				isDone := jt.target > 0 && jt.completed >= jt.target
				if isDone && !jt.seed {
					jt.job.tor.DisallowDataUpload()
				}
				evType := "progress"
				if isDone {
					evType = "completed"
				}
				emitEvent(jt.job.id, progressEvent{
					Type:            evType,
					Title:           jt.job.tor.Name(),
					TotalBytes:      jt.target,
					DownloadedBytes: jt.completed,
					DownMbps:        downMbps,
					LinkRatesMbps:   jobRates,
					LinkBytes:       totals,
				})
			}
		}
	}
}

func buildFileEntries(j *torrentJob) []FileEntry {
	files := j.tor.Files()
	out := make([]FileEntry, len(files))
	j.mu.Lock()
	sel := j.selected
	j.mu.Unlock()
	largestVid := -1
	var largestSize int64 = -1
	for i, f := range files {
		isVid := isVideoFilename(f.DisplayPath())
		if isVid && f.Length() > largestSize {
			largestSize = f.Length()
			largestVid = i
		}
		out[i] = FileEntry{
			Index:     i,
			Path:      f.DisplayPath(),
			SizeBytes: f.Length(),
			Selected:  sel[i],
			IsVideo:   isVid,
		}
	}
	if len(sel) == 0 && largestVid >= 0 {
		out[largestVid].Selected = true
	} else if len(sel) == 0 && len(out) > 0 {
		out[0].Selected = true
	}
	return out
}

func isVideoFilename(name string) bool {
	lower := strings.ToLower(name)
	for _, ext := range []string{".mp4", ".mkv", ".webm", ".mov", ".m4v", ".avi", ".ts"} {
		if strings.HasSuffix(lower, ext) {
			return true
		}
	}
	return false
}

func emitEvent(jobID string, evt progressEvent) {
	engineMu.Lock()
	l := evtList
	engineMu.Unlock()
	if l == nil {
		return
	}
	if raw, err := json.Marshal(evt); err == nil {
		l.OnTorrentEvent(jobID, string(raw))
	}
}
