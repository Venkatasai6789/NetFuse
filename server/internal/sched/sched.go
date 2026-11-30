// Package sched implements the return-path multipath packet schedulers (ARCH §10.2, Prompt 19).
package sched

import (
	"math"
	"net"
	"sync"
)

type Role int

const (
	RoleAggregate Role = iota
	RoleBackupOnly
	RoleDisabled
)

type PathState struct {
	PathID        byte
	Addr          net.Addr
	Role          Role
	Ready         bool
	BudgetOK      bool
	Unmetered     bool
	EstRateBps    float64
	RTTMs         float64
	QueueBytes    int64
	QueueCapBytes int64
}

type Scheduler interface {
	Choose(paths []*PathState, packetLen int) *PathState
}

func eligible(paths []*PathState) []*PathState {
	var primary []*PathState
	for _, p := range paths {
		capBytes := p.QueueCapBytes
		if capBytes <= 0 {
			capBytes = 512 * 1024
		}
		if p.Ready && p.Role == RoleAggregate && p.BudgetOK && p.QueueBytes < capBytes {
			primary = append(primary, p)
		}
	}
	if len(primary) > 0 {
		return primary
	}
	var backup []*PathState
	for _, p := range paths {
		capBytes := p.QueueCapBytes
		if capBytes <= 0 {
			capBytes = 512 * 1024
		}
		if p.Ready && p.Role == RoleBackupOnly && p.BudgetOK && p.QueueBytes < capBytes {
			backup = append(backup, p)
		}
	}
	return backup
}

// WRRScheduler (v1) distributes packets proportionally to measured path rate.
type WRRScheduler struct {
	mu     sync.Mutex
	cursor uint64
}

func (s *WRRScheduler) Choose(paths []*PathState, _ int) *PathState {
	cands := eligible(paths)
	if len(cands) == 0 {
		return nil
	}
	weights := make([]uint64, len(cands))
	var total uint64
	for i, p := range cands {
		w := uint64(math.Max(1, p.EstRateBps/1_000_000.0))
		weights[i] = w
		total += w
	}
	s.mu.Lock()
	slot := s.cursor % total
	s.cursor++
	s.mu.Unlock()

	for i, w := range weights {
		if slot < w {
			return cands[i]
		}
		slot -= w
	}
	return cands[0]
}

// ECFScheduler (v2) picks the eligible path with lowest estimated completion time.
type ECFScheduler struct{}

func (s *ECFScheduler) Choose(paths []*PathState, packetLen int) *PathState {
	cands := eligible(paths)
	if len(cands) == 0 {
		return nil
	}
	var best *PathState
	bestTime := math.Inf(1)
	for _, p := range cands {
		rate := math.Max(p.EstRateBps, 1.0)
		est := float64(p.QueueBytes+int64(packetLen))*8.0/rate + p.RTTMs/2000.0
		if p.Unmetered {
			est *= 0.95
		}
		if est < bestTime {
			bestTime = est
			best = p
		}
	}
	return best
}
