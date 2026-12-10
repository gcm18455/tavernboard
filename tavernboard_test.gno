package tavernboard

import (
	"chain"
	"chain/banker"
	"testing"
)

// Test actors: arbitrary valid bech32 addresses (test-only, no real funds).
// The bech32 human-readable part for Gno addresses is "g".
var (
	posterAddr = address("g1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqluuxe")
	workerAddr = address("g1qyqszqgpqyqszqgpqyqszqgpqyqszqgpp0aavc")
	otherAddr  = address("g1qgpqyqszqgpqyqszqgpqyqszqgpqyqszstmc8w")
)

// resetState clears realm state so each test starts from a clean board.
// (Bank balances are per-test-machine; money assertions below use
// before/after diffs so they hold either way.)
func resetState() {
	tasks = map[int64]*Task{}
	taskOrder = []int64{}
	nextTaskID = 1
	heldTotal = 0
}

// asUser simulates a direct user call (gnokey maketx call) from addr with
// send coins attached. The send envelope is credited to the realm by
// issuing the coins straight to the realm address, as the chain would
// on a real maketx call -send.
func asUser(cur realm, addr address, send chain.Coins) {
	testing.IssueCoins(chain.PackageAddress(realmPath), send)
	testing.SetOriginCaller(addr)
	testing.SetOriginSend(send)
	testing.SetRealm(testing.NewUserRealm(addr))
}

// postAs posts a task as addr with bounty ugnot and returns the new id.
func postAs(cur realm, addr address, title, desc string, deadline, bounty int64) int64 {
	coins := chain.NewCoins(chain.NewCoin(denomUgnot, bounty))
	asUser(cur, addr, coins)
	return PostTask(cross(cur), title, desc, deadline)
}

// balanceOf reads an address's ugnot balance from the test bank.
func balanceOf(addr address) int64 {
	return banker.NewReadonlyBanker().GetCoin(addr, denomUgnot)
}

// now returns the test machine's current unix time.
func now() int64 {
	return testing.GetContext().Time.Unix()
}

func TestPostClaimCompletePaysOut(cur realm, t *testing.T) {
	resetState()
	ro := banker.NewReadonlyBanker()

	workerBefore := ro.GetCoin(workerAddr, denomUgnot)
	realmBefore := GetBalance()

	id := postAs(cur, posterAddr, "Repaint the tavern sign", "Sand and repaint the hanging sign.", now()+3600, 1000000)
	if id != 1 {
		t.Fatalf("first task id = %d, want 1", id)
	}
	// Escrow: the realm received the bounty, and the board tracks it.
	if got := GetBalance() - realmBefore; got != 1000000 {
		t.Fatalf("realm balance delta = %d, want 1000000", got)
	}
	if HeldTotal() != 1000000 {
		t.Fatalf("HeldTotal() = %d, want 1000000", HeldTotal())
	}
	task, ok := GetTask(id)
	if !ok {
		t.Fatalf("GetTask(%d) not found", id)
	}
	if task.Status != StatusOpen || task.Poster != posterAddr || task.Bounty != 1000000 {
		t.Fatalf("posted task = %+v, want open task by poster with bounty 1000000", task)
	}
	if TaskCount() != 1 || len(ListTasks()) != 1 || len(ListTasksByStatus("open")) != 1 {
		t.Fatalf("counts after post: TaskCount=%d ListTasks=%d open=%d, want 1/1/1", TaskCount(), len(ListTasks()), len(ListTasksByStatus("open")))
	}

	// Claim as the worker.
	asUser(cur, workerAddr, chain.NewCoins())
	ClaimTask(cross(cur), id)
	task, _ = GetTask(id)
	if task.Status != StatusClaimed || task.Claimer != workerAddr {
		t.Fatalf("claimed task = %+v, want claimed by worker", task)
	}
	if len(ListTasksByStatus("open")) != 0 || len(ListTasksByStatus("claimed")) != 1 {
		t.Fatalf("counts after claim: open=%d claimed=%d, want 0/1", len(ListTasksByStatus("open")), len(ListTasksByStatus("claimed")))
	}

	// Complete as the poster: the worker is paid, the realm is drained.
	asUser(cur, posterAddr, chain.NewCoins())
	CompleteTask(cross(cur), id)
	if got := ro.GetCoin(workerAddr, denomUgnot) - workerBefore; got != 1000000 {
		t.Fatalf("worker balance delta = %d, want 1000000", got)
	}
	if got := GetBalance() - realmBefore; got != 0 {
		t.Fatalf("realm balance delta after payout = %d, want 0", got)
	}
	if HeldTotal() != 0 {
		t.Fatalf("HeldTotal() after payout = %d, want 0", HeldTotal())
	}
	task, _ = GetTask(id)
	if task.Status != StatusCompleted {
		t.Fatalf("task status = %v, want completed", task.Status)
	}
	if len(ListTasksByStatus("completed")) != 1 {
		t.Fatalf("completed count = %d, want 1", len(ListTasksByStatus("completed")))
	}
}

func TestCancelRefundsPoster(cur realm, t *testing.T) {
	resetState()
	posterBefore := balanceOf(posterAddr)
	realmBefore := GetBalance()

	id := postAs(cur, posterAddr, "Sweep the cellar", "Sweep and mop the cellar floor.", now()+3600, 500000)
	asUser(cur, posterAddr, chain.NewCoins())
	CancelTask(cross(cur), id)

	if got := balanceOf(posterAddr) - posterBefore; got != 500000 {
		t.Fatalf("poster balance delta = %d, want 500000", got)
	}
	if got := GetBalance() - realmBefore; got != 0 {
		t.Fatalf("realm balance delta after refund = %d, want 0", got)
	}
	if HeldTotal() != 0 {
		t.Fatalf("HeldTotal() after refund = %d, want 0", HeldTotal())
	}
	task, _ := GetTask(id)
	if task.Status != StatusCancelled {
		t.Fatalf("task status = %v, want cancelled", task.Status)
	}
}

func TestReclaimAfterExpiry(cur realm, t *testing.T) {
	resetState()
	posterBefore := balanceOf(posterAddr)

	id := postAs(cur, posterAddr, "Tune the piano", "Tune the old piano in the corner.", now()+3600, 2000000)
	asUser(cur, workerAddr, chain.NewCoins())
	ClaimTask(cross(cur), id)

	// Move chain time 3605 seconds past the deadline (5 seconds per
	// height, so 721 heights). The task is now expired and uncompleted.
	testing.SkipHeights(721)

	asUser(cur, posterAddr, chain.NewCoins())
	ReclaimTask(cross(cur), id)

	if got := balanceOf(posterAddr) - posterBefore; got != 2000000 {
		t.Fatalf("poster balance delta = %d, want 2000000", got)
	}
	if HeldTotal() != 0 {
		t.Fatalf("HeldTotal() after reclaim = %d, want 0", HeldTotal())
	}
	task, _ := GetTask(id)
	if task.Status != StatusReclaimed {
		t.Fatalf("task status = %v, want reclaimed", task.Status)
	}
}

func TestListAndQuery(cur realm, t *testing.T) {
	resetState()

	id1 := postAs(cur, posterAddr, "Task one", "", now()+3600, 100000)
	id2 := postAs(cur, posterAddr, "Task two", "", now()+7200, 200000)
	if id1 != 1 || id2 != 2 {
		t.Fatalf("task ids = %d, %d, want 1, 2", id1, id2)
	}
	if TaskCount() != 2 {
		t.Fatalf("TaskCount() = %d, want 2", TaskCount())
	}
	all := ListTasks()
	if len(all) != 2 || all[0].ID != 1 || all[1].ID != 2 {
		t.Fatalf("ListTasks() = %v, want ids 1, 2 in order", all)
	}
	if _, ok := GetTask(999); ok {
		t.Fatalf("GetTask(999) found a task, want not found")
	}
	if len(ListTasksByStatus("bogus")) != 0 {
		t.Fatalf("ListTasksByStatus(bogus) matched tasks, want none")
	}

	asUser(cur, workerAddr, chain.NewCoins())
	ClaimTask(cross(cur), id1)
	if len(ListTasksByStatus("open")) != 1 || len(ListTasksByStatus("claimed")) != 1 {
		t.Fatalf("after one claim: open=%d claimed=%d, want 1/1", len(ListTasksByStatus("open")), len(ListTasksByStatus("claimed")))
	}

	// Render lists the board and shows a single task by id.
	board := Render("")
	if board == "" {
		t.Fatalf("Render(\"\") is empty")
	}
	one := Render("/1")
	if one == "" {
		t.Fatalf("Render(\"/1\") is empty")
	}
}
