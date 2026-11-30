package main

import (
	"bytes"
	"crypto/ecdh"
	"crypto/rand"
	"encoding/binary"
	"net"
	"testing"
	"time"

	"github.com/netfuse/server/internal/metrics"
	"github.com/netfuse/server/internal/proto"
	"github.com/netfuse/server/internal/sched"
	"github.com/netfuse/server/internal/session"
)

func TestBondEngineMultipathProbeRekeyAndReturnRouting(t *testing.T) {
	reg := &metrics.Registry{}
	tun := NewMemoryTun(32)
	defer tun.Close()

	mgr := session.NewManager(reg, func(_ *session.Session, pkt []byte) {
		_ = tun.WritePacket(pkt)
	})
	eng := NewBondEngine(mgr, &sched.ECFScheduler{}, reg, tun, nil)

	// Provision session
	clientPriv, _ := ecdh.X25519().GenerateKey(rand.Reader)
	sess, serverPubBytes, err := mgr.Create("dev_1", "in-maa-1", clientPriv.PublicKey().Bytes())
	if err != nil {
		t.Fatalf("create session: %v", err)
	}
	serverPubObj, _ := ecdh.X25519().NewPublicKey(serverPubBytes)
	shared, _ := clientPriv.ECDH(serverPubObj)
	clientKeys, _ := proto.DeriveFromSharedSecret(shared, clientPriv.PublicKey().Bytes(), serverPubBytes)

	now := time.Now()
	wifiAddr := &net.UDPAddr{IP: net.ParseIP("203.0.113.10"), Port: 41001}
	cellAddr := &net.UDPAddr{IP: net.ParseIP("198.51.100.20"), Port: 52002}

	// 1. PROBE on path 1 receives authenticated PROBE_ACK
	var ackBytes []byte
	probePayload := make([]byte, 8)
	binary.BigEndian.PutUint64(probePayload, uint64(now.UnixMilli()))
	probeFrame, _ := proto.Seal(clientKeys.ClientToServer[:], proto.Header{
		Version: proto.Version, Type: proto.TypeProbe, PathID: 1, SessionID: sess.SessionID, PacketNumber: 1,
	}, probePayload)
	eng.HandleDatagram(probeFrame, wifiAddr, func(b []byte) error {
		ackBytes = append([]byte(nil), b...)
		return nil
	}, now)
	if len(ackBytes) == 0 {
		t.Fatalf("expected PROBE_ACK reply")
	}
	ackH, ackPt, err := proto.Open(clientKeys.ServerToClient[:], ackBytes)
	if err != nil || ackH.Type != proto.TypeProbeAck || len(ackPt) != 16 {
		t.Fatalf("invalid PROBE_ACK: err=%v hdr=%+v len=%d", err, ackH, len(ackPt))
	}

	// 2. Out-of-order DATA arriving across Wi-Fi (path 1) and Cellular (path 2) reorders cleanly!
	pkt3, _ := proto.Seal(clientKeys.ClientToServer[:], proto.Header{
		Version: proto.Version, Type: proto.TypeData, PathID: 2, SessionID: sess.SessionID, PacketNumber: 3,
	}, []byte("packet-three"))
	pkt2, _ := proto.Seal(clientKeys.ClientToServer[:], proto.Header{
		Version: proto.Version, Type: proto.TypeData, PathID: 1, SessionID: sess.SessionID, PacketNumber: 2,
	}, []byte("packet-two"))

	var returnFrames [][]byte
	eng.HandleDatagram(pkt3, cellAddr, func(b []byte) error { returnFrames = append(returnFrames, b); return nil }, now)
	eng.HandleDatagram(pkt2, wifiAddr, func(b []byte) error { returnFrames = append(returnFrames, b); return nil }, now)

	// Reorder buffer starts at next=1; advance tick past timeout so pn 2 then pn 3 deliver in order
	mgr.TickAll(now.Add(200 * time.Millisecond))
	got1 := <-tun.Incoming
	got2 := <-tun.Incoming
	if string(got1) != "packet-two" || string(got2) != "packet-three" {
		t.Fatalf("expected ordered delivery [packet-two, packet-three], got [%q, %q]", got1, got2)
	}

	// 3. Replaying pkt2 on path 2 is dropped silently
	beforeReplay := reg.PacketsReplayDrop.Load()
	eng.HandleDatagram(pkt2, cellAddr, nil, now)
	if reg.PacketsReplayDrop.Load() != beforeReplay+1 {
		t.Fatalf("expected replay drop counter increment")
	}

	// 4. Dual-epoch rekey: epoch 0 frame still accepted during 30s grace window AND epoch 1 works!
	clientPriv2, _ := ecdh.X25519().GenerateKey(rand.Reader)
	epoch, serverPub2Bytes, err := mgr.Rekey(sess.ID, clientPriv2.PublicKey().Bytes())
	if err != nil || epoch != 1 {
		t.Fatalf("rekey failed: epoch=%d err=%v", epoch, err)
	}
	serverPub2, _ := ecdh.X25519().NewPublicKey(serverPub2Bytes)
	shared2, _ := clientPriv2.ECDH(serverPub2)
	keys2, _ := proto.DeriveFromSharedSecret(shared2, clientPriv2.PublicKey().Bytes(), serverPub2Bytes)

	pkt4OldEpoch, _ := proto.Seal(clientKeys.ClientToServer[:], proto.Header{
		Version: proto.Version, Type: proto.TypeData, PathID: 1, Reserved: 0, SessionID: sess.SessionID, PacketNumber: 4,
	}, []byte("epoch-zero-grace"))
	pkt5NewEpoch, _ := proto.Seal(keys2.ClientToServer[:], proto.Header{
		Version: proto.Version, Type: proto.TypeData, PathID: 2, Reserved: 1, SessionID: sess.SessionID, PacketNumber: 5,
	}, []byte("epoch-one-live"))
	eng.HandleDatagram(pkt4OldEpoch, wifiAddr, nil, now)
	eng.HandleDatagram(pkt5NewEpoch, cellAddr, nil, now)
	if got := string(<-tun.Incoming); got != "epoch-zero-grace" {
		t.Fatalf("expected epoch-zero-grace, got %q", got)
	}
	if got := string(<-tun.Incoming); got != "epoch-one-live" {
		t.Fatalf("expected epoch-one-live, got %q", got)
	}

	// 5. Return-path packet from TUN to client InnerIP encrypts with epoch 1 s2c key and delivers
	innerIPv4 := make([]byte, 28)
	innerIPv4[0] = 0x45
	copy(innerIPv4[16:20], sess.InnerIP.To4())
	copy(innerIPv4[20:], []byte("downlink"))
	if err := eng.ForwardReturnPacket(innerIPv4, now); err != nil {
		t.Fatalf("ForwardReturnPacket: %v", err)
	}
	if len(returnFrames) == 0 {
		t.Fatalf("expected encrypted return frame on active path")
	}
	_, decReturn, err := proto.Open(keys2.ServerToClient[:], returnFrames[0])
	if err != nil || !bytes.Equal(decReturn, innerIPv4) {
		t.Fatalf("return frame failed authentication or payload mismatch: %v", err)
	}
}

func TestBondEngineMergesTrafficAcrossTwoAggregatePathsAndRespectsBackupRole(t *testing.T) {
	reg := &metrics.Registry{}
	tun := NewMemoryTun(64)
	defer tun.Close()

	mgr := session.NewManager(reg, func(_ *session.Session, pkt []byte) {
		_ = tun.WritePacket(pkt)
	})
	eng := NewBondEngine(mgr, &sched.ECFScheduler{}, reg, tun, nil)

	clientPriv, _ := ecdh.X25519().GenerateKey(rand.Reader)
	sess, serverPubBytes, err := mgr.Create("dev_merge", "in-maa-1", clientPriv.PublicKey().Bytes())
	if err != nil {
		t.Fatalf("create session: %v", err)
	}
	serverPubObj, _ := ecdh.X25519().NewPublicKey(serverPubBytes)
	shared, _ := clientPriv.ECDH(serverPubObj)
	clientKeys, _ := proto.DeriveFromSharedSecret(shared, clientPriv.PublicKey().Bytes(), serverPubBytes)

	now := time.Now()
	p1Addr := &net.UDPAddr{IP: net.ParseIP("203.0.113.1"), Port: 40001}
	p2Addr := &net.UDPAddr{IP: net.ParseIP("198.51.100.2"), Port: 40002}

	var p1Count, p2Count int
	sendProbe := func(pathID byte, roleByte byte, pn uint64, addr net.Addr, counter *int) {
		payload := make([]byte, 9)
		binary.BigEndian.PutUint64(payload[:8], uint64(now.UnixMilli()))
		payload[8] = roleByte
		f, _ := proto.Seal(clientKeys.ClientToServer[:], proto.Header{
			Version: proto.Version, Type: proto.TypeProbe, PathID: pathID, SessionID: sess.SessionID, PacketNumber: pn,
		}, payload)
		eng.HandleDatagram(f, addr, func(_ []byte) error {
			*counter++
			return nil
		}, now)
	}

	// Both paths in Aggregate role (0)
	sendProbe(1, 0, 1, p1Addr, &p1Count)
	sendProbe(2, 0, 2, p2Addr, &p2Count)
	p1Count, p2Count = 0, 0

	innerPkt := make([]byte, 1280)
	innerPkt[0] = 0x45
	copy(innerPkt[16:20], sess.InnerIP.To4())
	for i := 0; i < 60; i++ {
		if err := eng.ForwardReturnPacket(innerPkt, now.Add(time.Duration(i)*100*time.Microsecond)); err != nil {
			t.Fatalf("ForwardReturnPacket %d: %v", i, err)
		}
	}
	if p1Count < 15 || p2Count < 15 {
		t.Fatalf("expected merged return traffic across both Aggregate paths, got p1=%d p2=%d", p1Count, p2Count)
	}

	// 16-byte probe carrying real client telemetry updates path rate & RTT in bondd
	p16 := make([]byte, 16)
	binary.BigEndian.PutUint64(p16[:8], uint64(now.UnixMilli()))
	p16[8] = 0 // Aggregate
	p16[9] = 1 // Unmetered
	binary.BigEndian.PutUint32(p16[10:14], 425) // 42.5 Mbps
	binary.BigEndian.PutUint16(p16[14:16], 18)  // 18 ms RTT
	f16, _ := proto.Seal(clientKeys.ClientToServer[:], proto.Header{
		Version: proto.Version, Type: proto.TypeProbe, PathID: 1, SessionID: sess.SessionID, PacketNumber: 99,
	}, p16)
	eng.HandleDatagram(f16, p1Addr, func(_ []byte) error {
		p1Count++
		return nil
	}, now)
	stats := mgr.StatsSnapshot(now)
	if len(stats) == 0 || len(stats[0].Paths) < 2 {
		t.Fatalf("expected stats snapshot for both paths, got %+v", stats)
	}

	// Demote path 2 to BackupOnly (role=1): healthy path 1 should carry 100% of packets
	sendProbe(2, 1, 3, p2Addr, &p2Count)
	p1Count, p2Count = 0, 0
	for i := 0; i < 20; i++ {
		_ = eng.ForwardReturnPacket(innerPkt, now.Add(50*time.Millisecond+time.Duration(i)*time.Millisecond))
	}
	if p1Count != 20 || p2Count != 0 {
		t.Fatalf("expected BackupOnly path 2 to stay idle while path 1 is healthy, got p1=%d p2=%d", p1Count, p2Count)
	}
}
