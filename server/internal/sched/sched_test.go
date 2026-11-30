package sched

import "testing"

func TestSchedulersRespectRolesBudgetsAndECF(t *testing.T) {
	disabled := &PathState{PathID: 1, Role: RoleDisabled, Ready: true, BudgetOK: true, EstRateBps: 100e6, RTTMs: 10}
	overBudget := &PathState{PathID: 2, Role: RoleAggregate, Ready: true, BudgetOK: false, EstRateBps: 100e6, RTTMs: 10}
	backup := &PathState{PathID: 3, Role: RoleBackupOnly, Ready: true, BudgetOK: true, EstRateBps: 50e6, RTTMs: 25}

	for _, sc := range []Scheduler{&WRRScheduler{}, &ECFScheduler{}} {
		if got := sc.Choose([]*PathState{disabled, overBudget}, 1200); got != nil {
			t.Fatalf("expected nil when only disabled/over-budget paths exist, got %d", got.PathID)
		}
		if got := sc.Choose([]*PathState{disabled, overBudget, backup}, 1200); got == nil || got.PathID != 3 {
			t.Fatalf("expected backup fallback path 3, got %v", got)
		}
	}

	congested := &PathState{PathID: 1, Role: RoleAggregate, Ready: true, BudgetOK: true, Unmetered: true, EstRateBps: 100e6, RTTMs: 14, QueueBytes: 400_000}
	clear := &PathState{PathID: 2, Role: RoleAggregate, Ready: true, BudgetOK: true, Unmetered: false, EstRateBps: 80e6, RTTMs: 20, QueueBytes: 0}
	ecf := &ECFScheduler{}
	if got := ecf.Choose([]*PathState{congested, clear}, 1200); got == nil || got.PathID != 2 {
		t.Fatalf("ECF should prefer uncongested path 2, got %v", got)
	}
}
