// Package session manages live NetFuse multipath sessions, X25519 key agreement,
// dual-epoch zero-loss rekey, path roaming by SessionID, and inner IPv4 allocation.
package session

import (
	"crypto/rand"
	"encoding/binary"
	"errors"
	"fmt"
	"net"
	"sync"
	"sync/atomic"
	"time"

	"github.com/netfuse/server/internal/metrics"
	"github.com/netfuse/server/internal/proto"
	"github.com/netfuse/server/internal/reorder"
	"github.com/netfuse/server/internal/sched"
)

var (
	ErrSessionNotFound = errors.New("session not found")
	ErrDraining        = errors.New("server is draining new sessions")
)

type PathEndpoint struct {
	State      sched.PathState
	LastSeen   time.Time
	LastDrain  time.Time
	SendFunc   func([]byte) error
	PacketsIn  uint64
	PacketsOut uint64
	BytesIn    uint64
	BytesOut   uint64
}

type PathStats struct {
	PathID     byte   `json:"pathId"`
	Role       string `json:"role"`
	Ready      bool   `json:"ready"`
	PacketsIn  uint64 `json:"packetsIn"`
	PacketsOut uint64 `json:"packetsOut"`
	BytesIn    uint64 `json:"bytesIn"`
	BytesOut   uint64 `json:"bytesOut"`
	QueueBytes int64  `json:"queueBytes"`
}

type SessionStats struct {
	SessionNum uint64      `json:"sessionNum"`
	InnerIP    string      `json:"innerIp"`
	Paths      []PathStats `json:"paths"`
}

type Session struct {
	mu           sync.RWMutex
	ID           string
	SessionID    uint64
	DeviceID     string
	ServerID     string
	InnerIP      net.IP
	MTU          int
	CreatedAt    time.Time
	ExpiresAt    time.Time

	CurrentEpoch byte
	CurrentKeys  proto.SessionKeys
	PrevEpoch    byte
	PrevKeys     *proto.SessionKeys
	PrevValidTil time.Time

	Replay  proto.ReplayWindow
	Reorder *reorder.Buffer
	Paths   map[byte]*PathEndpoint
	OutSeq  atomic.Uint64
}

// OpenFrame authenticates a client->server frame using the session's current epoch key,
// falling back to the previous epoch key during the 30-second rekey grace window.
func (s *Session) OpenFrame(frame []byte, now time.Time) (proto.Header, []byte, error) {
	s.mu.RLock()
	currEpoch := s.CurrentEpoch
	currKey := s.CurrentKeys.ClientToServer
	var prevKey [proto.KeyLen]byte
	hasPrev := s.PrevKeys != nil && now.Before(s.PrevValidTil)
	prevEpoch := s.PrevEpoch
	if hasPrev {
		prevKey = s.PrevKeys.ClientToServer
	}
	s.mu.RUnlock()

	h, err := proto.ParseHeader(frame)
	if err != nil {
		return proto.Header{}, nil, err
	}
	if h.Reserved == currEpoch {
		return proto.Open(currKey[:], frame)
	}
	if hasPrev && h.Reserved == prevEpoch {
		return proto.Open(prevKey[:], frame)
	}
	return proto.Header{}, nil, proto.ErrAuthFailed
}

// SealReturn encrypts a server->client payload with the current s2c key and next monotonic sequence.
func (s *Session) SealReturn(pktType, pathID byte, payload []byte) ([]byte, error) {
	s.mu.RLock()
	epoch := s.CurrentEpoch
	key := s.CurrentKeys.ServerToClient
	s.mu.RUnlock()

	pn := s.OutSeq.Add(1)
	h := proto.Header{
		Version:      proto.Version,
		Type:         pktType,
		PathID:       pathID,
		Reserved:     epoch,
		SessionID:    s.SessionID,
		PacketNumber: pn,
	}
	return proto.Seal(key[:], h, payload)
}

// TouchPath records or updates the authenticated remote address for a PathID (supports NAT roaming).
func (s *Session) TouchPath(pathID byte, addr net.Addr, send func([]byte) error, now time.Time) {
	s.mu.Lock()
	defer s.mu.Unlock()
	ep, ok := s.Paths[pathID]
	if !ok {
		ep = &PathEndpoint{
			LastDrain: now,
			State: sched.PathState{
				PathID:     pathID,
				Role:       sched.RoleAggregate,
				Ready:      true,
				BudgetOK:   true,
				Unmetered:  pathID == 1,
				EstRateBps: 50_000_000,
				RTTMs:      20,
			},
		}
		s.Paths[pathID] = ep
	}
	ep.State.Addr = addr
	ep.State.Ready = true
	if send != nil {
		ep.SendFunc = send
	}
	ep.LastSeen = now
}

// SetPathMetrics updates path role, metering flag, estimated downstream capacity, and RTT from authenticated client probes.
func (s *Session) SetPathMetrics(pathID byte, role sched.Role, unmetered bool, estRateBps float64, rttMs float64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if ep, ok := s.Paths[pathID]; ok {
		ep.State.Role = role
		ep.State.Unmetered = unmetered
		if estRateBps > 0 {
			ep.State.EstRateBps = estRateBps
		}
		if rttMs > 0 {
			ep.State.RTTMs = rttMs
		}
	}
}

// RecordPathReceived tracks authenticated inbound traffic counters for a PathID.
func (s *Session) RecordPathReceived(pathID byte, n int) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if ep, ok := s.Paths[pathID]; ok {
		ep.PacketsIn++
		ep.BytesIn += uint64(n)
	}
}

// RecordPathSent tracks outbound encrypted traffic counters and updates virtual ECF queue pacing
// so ECFScheduler splits high-throughput return streams across all eligible Aggregate paths.
func (s *Session) RecordPathSent(pathID byte, n int, now time.Time) {
	s.mu.Lock()
	defer s.mu.Unlock()
	ep, ok := s.Paths[pathID]
	if !ok {
		return
	}
	ep.PacketsOut++
	ep.BytesOut += uint64(n)
	ep.State.QueueBytes += int64(n)
	if ep.LastDrain.IsZero() {
		ep.LastDrain = now
	}
}

// SnapshotPaths drains virtual queues according to elapsed time and returns active path descriptors.
func (s *Session) SnapshotPaths(now time.Time) ([]*sched.PathState, map[byte]func([]byte) error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	states := make([]*sched.PathState, 0, len(s.Paths))
	senders := make(map[byte]func([]byte) error, len(s.Paths))
	for pid, ep := range s.Paths {
		if now.Sub(ep.LastSeen) > 30*time.Second {
			continue
		}
		if !ep.LastDrain.IsZero() && now.After(ep.LastDrain) {
			dtSec := now.Sub(ep.LastDrain).Seconds()
			drained := int64(dtSec * (ep.State.EstRateBps / 8.0))
			if drained > 0 {
				if drained >= ep.State.QueueBytes {
					ep.State.QueueBytes = 0
				} else {
					ep.State.QueueBytes -= drained
				}
			}
		}
		ep.LastDrain = now
		cp := ep.State
		states = append(states, &cp)
		senders[pid] = ep.SendFunc
	}
	return states, senders
}

func (s *Session) ZeroKeys() {
	s.mu.Lock()
	defer s.mu.Unlock()
	clear(s.CurrentKeys.ClientToServer[:])
	clear(s.CurrentKeys.ServerToClient[:])
	if s.PrevKeys != nil {
		clear(s.PrevKeys.ClientToServer[:])
		clear(s.PrevKeys.ServerToClient[:])
		s.PrevKeys = nil
	}
}

type Manager struct {
	mu        sync.RWMutex
	draining  atomic.Bool
	byID      map[string]*Session
	byNum     map[uint64]*Session
	byInnerIP map[string]*Session
	nextHost  uint32
	metrics   *metrics.Registry
	deliver   func(*Session, []byte)
}

func NewManager(reg *metrics.Registry, deliver func(*Session, []byte)) *Manager {
	if deliver == nil {
		deliver = func(*Session, []byte) {}
	}
	return &Manager{
		byID:      make(map[string]*Session),
		byNum:     make(map[uint64]*Session),
		byInnerIP: make(map[string]*Session),
		nextHost:  2, // 10.8.0.1 is TUN gateway
		metrics:   reg,
		deliver:   deliver,
	}
}

func (m *Manager) SetDraining(v bool) { m.draining.Store(v) }
func (m *Manager) IsDraining() bool   { return m.draining.Load() }

func randomUint64() uint64 {
	var b [8]byte
	_, _ = rand.Read(b[:])
	v := binary.BigEndian.Uint64(b[:])
	if v == 0 {
		v = 1
	}
	return v
}

// Create provisions a new encrypted multipath session via X25519 + HKDF-SHA256.
func (m *Manager) Create(deviceID, serverID string, clientPub []byte) (*Session, []byte, error) {
	if m.IsDraining() {
		return nil, nil, ErrDraining
	}
	serverPriv, err := proto.GenerateX25519Key()
	if err != nil {
		return nil, nil, err
	}
	keys, err := proto.DeriveServerSessionKeys(serverPriv, clientPub)
	if err != nil {
		return nil, nil, err
	}

	m.mu.Lock()
	defer m.mu.Unlock()

	host := m.nextHost
	m.nextHost++
	if m.nextHost > 65530 {
		m.nextHost = 2
	}
	ip := net.IPv4(10, 8, byte(host>>8), byte(host&0xff))
	sidNum := randomUint64()
	sidStr := fmt.Sprintf("sess_%016x", sidNum)
	now := time.Now().UTC()

	sess := &Session{
		ID:           sidStr,
		SessionID:    sidNum,
		DeviceID:     deviceID,
		ServerID:     serverID,
		InnerIP:      ip,
		MTU:          1280,
		CreatedAt:    now,
		ExpiresAt:    now.Add(24 * time.Hour),
		CurrentEpoch: 0,
		CurrentKeys:  keys,
		Replay:       proto.NewReplayWindow(4096),
		Paths:        make(map[byte]*PathEndpoint),
	}
	sess.Reorder = reorder.New(280*time.Millisecond, func(pkt []byte) {
		m.deliver(sess, pkt)
	})

	m.byID[sidStr] = sess
	m.byNum[sidNum] = sess
	m.byInnerIP[ip.String()] = sess
	if m.metrics != nil {
		m.metrics.SessionsCreated.Add(1)
		m.metrics.ActiveSessions.Store(int64(len(m.byID)))
	}
	return sess, serverPriv.PublicKey().Bytes(), nil
}

// Rekey derives next-epoch keys while retaining previous keys for 30 s to prevent packet loss.
func (m *Manager) Rekey(id string, clientPub []byte) (byte, []byte, error) {
	m.mu.RLock()
	sess, ok := m.byID[id]
	m.mu.RUnlock()
	if !ok {
		return 0, nil, ErrSessionNotFound
	}
	serverPriv, err := proto.GenerateX25519Key()
	if err != nil {
		return 0, nil, err
	}
	newKeys, err := proto.DeriveServerSessionKeys(serverPriv, clientPub)
	if err != nil {
		return 0, nil, err
	}

	sess.mu.Lock()
	prev := sess.CurrentKeys
	sess.PrevKeys = &prev
	sess.PrevEpoch = sess.CurrentEpoch
	sess.PrevValidTil = time.Now().UTC().Add(30 * time.Second)
	sess.CurrentEpoch++
	sess.CurrentKeys = newKeys
	epoch := sess.CurrentEpoch
	sess.mu.Unlock()

	if m.metrics != nil {
		m.metrics.SessionsRekeyed.Add(1)
	}
	return epoch, serverPriv.PublicKey().Bytes(), nil
}

func (m *Manager) Delete(id string) {
	m.mu.Lock()
	sess, ok := m.byID[id]
	if ok {
		delete(m.byID, id)
		delete(m.byNum, sess.SessionID)
		delete(m.byInnerIP, sess.InnerIP.String())
		sess.ZeroKeys()
	}
	count := int64(len(m.byID))
	m.mu.Unlock()
	if m.metrics != nil {
		m.metrics.ActiveSessions.Store(count)
	}
}

func (m *Manager) LookupByNum(sid uint64) *Session {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return m.byNum[sid]
}

func (m *Manager) LookupByInnerIP(ip net.IP) *Session {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return m.byInnerIP[ip.String()]
}

func (m *Manager) TickAll(now time.Time) {
	m.mu.RLock()
	list := make([]*Session, 0, len(m.byID))
	for _, s := range m.byID {
		list = append(list, s)
	}
	m.mu.RUnlock()
	for _, s := range list {
		s.Reorder.Tick(now)
	}
}

func roleLabel(r sched.Role) string {
	switch r {
	case sched.RoleAggregate:
		return "aggregate"
	case sched.RoleBackupOnly:
		return "backup_only"
	default:
		return "disabled"
	}
}

// StatsSnapshot returns redacted live per-session, per-path packet/byte counters (zero payloads or outer IPs).
func (m *Manager) StatsSnapshot(now time.Time) []SessionStats {
	m.mu.RLock()
	list := make([]*Session, 0, len(m.byID))
	for _, s := range m.byID {
		list = append(list, s)
	}
	m.mu.RUnlock()

	out := make([]SessionStats, 0, len(list))
	for _, s := range list {
		s.mu.RLock()
		paths := make([]PathStats, 0, len(s.Paths))
		for pid, ep := range s.Paths {
			paths = append(paths, PathStats{
				PathID:     pid,
				Role:       roleLabel(ep.State.Role),
				Ready:      ep.State.Ready && now.Sub(ep.LastSeen) <= 30*time.Second,
				PacketsIn:  ep.PacketsIn,
				PacketsOut: ep.PacketsOut,
				BytesIn:    ep.BytesIn,
				BytesOut:   ep.BytesOut,
				QueueBytes: ep.State.QueueBytes,
			})
		}
		out = append(out, SessionStats{
			SessionNum: s.SessionID,
			InnerIP:    s.InnerIP.String(),
			Paths:      paths,
		})
		s.mu.RUnlock()
	}
	return out
}
