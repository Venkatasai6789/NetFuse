// Package reorder provides the adaptive multipath packet reorder buffer (ARCH §10.4, Prompt 19).
package reorder

import (
	"sort"
	"sync"
	"time"
)

type heldPacket struct {
	pn        uint64
	payload   []byte
	arrivedAt time.Time
}

// Buffer holds out-of-order packets keyed by monotonic PacketNumber and drains
// strictly in order on arrival or periodic 10 ms ticks.
type Buffer struct {
	mu        sync.Mutex
	next      uint64
	timeout   time.Duration
	held      map[uint64]heldPacket
	lateDrops uint64
	deliver   func([]byte)
}

func New(timeout time.Duration, deliver func([]byte)) *Buffer {
	if timeout <= 0 {
		timeout = 150 * time.Millisecond
	}
	return &Buffer{
		next:    1,
		timeout: timeout,
		held:    make(map[uint64]heldPacket),
		deliver: deliver,
	}
}

// UpdateAdaptiveTimeout sets timeout = clamp(rttDiff + 2*jitter, 25ms, 150ms).
func (b *Buffer) UpdateAdaptiveTimeout(maxRTTDiff, maxJitter time.Duration) {
	b.mu.Lock()
	defer b.mu.Unlock()
	t := maxRTTDiff + 2*maxJitter
	if t < 25*time.Millisecond {
		t = 25 * time.Millisecond
	}
	if t > 150*time.Millisecond {
		t = 150 * time.Millisecond
	}
	b.timeout = t
}

func (b *Buffer) Timeout() time.Duration {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.timeout
}

func (b *Buffer) LateDrops() uint64 {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.lateDrops
}

func (b *Buffer) BufferedCount() int {
	b.mu.Lock()
	defer b.mu.Unlock()
	return len(b.held)
}

func (b *Buffer) OnPacket(pn uint64, payload []byte, now time.Time) {
	b.mu.Lock()
	if pn < b.next {
		b.lateDrops++
		b.mu.Unlock()
		return
	}
	if _, dup := b.held[pn]; dup {
		b.mu.Unlock()
		return
	}
	cp := append([]byte(nil), payload...)
	b.held[pn] = heldPacket{pn: pn, payload: cp, arrivedAt: now}
	ready := b.drainLocked(now)
	b.mu.Unlock()

	for _, pkt := range ready {
		b.deliver(pkt)
	}
}

func (b *Buffer) Tick(now time.Time) {
	b.mu.Lock()
	ready := b.drainLocked(now)
	b.mu.Unlock()

	for _, pkt := range ready {
		b.deliver(pkt)
	}
}

func (b *Buffer) drainLocked(now time.Time) [][]byte {
	if len(b.held) == 0 {
		return nil
	}
	keys := make([]uint64, 0, len(b.held))
	for k := range b.held {
		keys = append(keys, k)
	}
	sort.Slice(keys, func(i, j int) bool { return keys[i] < keys[j] })

	var out [][]byte
	for _, pn := range keys {
		item := b.held[pn]
		if pn == b.next || now.Sub(item.arrivedAt) >= b.timeout {
			delete(b.held, pn)
			b.next = pn + 1
			out = append(out, item.payload)
		} else {
			break
		}
	}
	return out
}
