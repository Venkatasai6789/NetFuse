package reorder

import (
	"encoding/binary"
	"math/rand"
	"sort"
	"testing"
	"time"
)

func TestReorderStrictlyMonotonicUnderLossAndJitter(t *testing.T) {
	var delivered []uint64
	buf := New(50*time.Millisecond, func(p []byte) {
		delivered = append(delivered, binary.BigEndian.Uint64(p))
	})

	buf.UpdateAdaptiveTimeout(300*time.Millisecond, 50*time.Millisecond)
	if buf.Timeout() != 150*time.Millisecond {
		t.Fatalf("expected cap 150ms, got %v", buf.Timeout())
	}
	buf.UpdateAdaptiveTimeout(5*time.Millisecond, 1*time.Millisecond)
	if buf.Timeout() != 25*time.Millisecond {
		t.Fatalf("expected floor 25ms, got %v", buf.Timeout())
	}
	buf.UpdateAdaptiveTimeout(40*time.Millisecond, 5*time.Millisecond)

	type arrival struct {
		at time.Time
		pn uint64
	}
	rng := rand.New(rand.NewSource(2026))
	base := time.Unix(1700000000, 0)
	var arrivals []arrival
	for pn := uint64(1); pn <= 300; pn++ {
		if rng.Float64() < 0.05 {
			continue
		}
		jitter := time.Duration(rng.Intn(40)-20) * time.Millisecond
		at := base.Add(time.Duration(pn)*5*time.Millisecond + jitter)
		arrivals = append(arrivals, arrival{at: at, pn: pn})
	}
	sort.Slice(arrivals, func(i, j int) bool { return arrivals[i].at.Before(arrivals[j].at) })

	var last time.Time
	for _, a := range arrivals {
		raw := make([]byte, 8)
		binary.BigEndian.PutUint64(raw, a.pn)
		buf.OnPacket(a.pn, raw, a.at)
		if a.at.After(last) {
			last = a.at
		}
	}
	buf.Tick(last.Add(200 * time.Millisecond))

	if len(delivered) < 200 {
		t.Fatalf("too few packets delivered: %d", len(delivered))
	}
	for i := 1; i < len(delivered); i++ {
		if delivered[i] <= delivered[i-1] {
			t.Fatalf("out-of-order delivery: %d after %d", delivered[i], delivered[i-1])
		}
	}
	if buf.BufferedCount() != 0 {
		t.Fatalf("expected empty buffer after tick, got %d", buf.BufferedCount())
	}
}
