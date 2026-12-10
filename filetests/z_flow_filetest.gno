// PKGPATH: gno.land/r/demo/tavernboard/filetests/z_flow_filetest
package z_flow_filetest

import (
	"chain"
	"testing"

	"gno.land/r/demo/tavernboard"
)

var (
	poster = address("g1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqluuxe")
	worker = address("g1qyqszqgpqyqszqgpqyqszqgpqyqszqgpp0aavc")
)

func callAs(cur realm, addr address) {
	testing.SetRealm(testing.NewUserRealm(addr))
	testing.SetOriginCaller(addr)
	testing.SetOriginSend(chain.NewCoins())
}

func post(cur realm, bounty int64) int64 {
	coins := chain.NewCoins(chain.NewCoin("ugnot", bounty))
	testing.IssueCoins(chain.PackageAddress("gno.land/r/demo/tavernboard"), coins)
	callAs(cur, poster)
	testing.SetOriginSend(coins)
	now := testing.GetContext().Time.Unix()
	return tavernboard.PostTask(cross(cur), "Task", "Do the thing.", now+3600)
}

func init(cur realm) {
	id1 := post(cur, 1000000)
	post(cur, 2000000)
	callAs(cur, worker)
	tavernboard.ClaimTask(cross(cur), id1)
	callAs(cur, poster)
	tavernboard.CompleteTask(cross(cur), id1)
}

func main() {
	// After the flow: 2 tasks posted, 1 completed (1M paid out),
	// 1 still open holding 2M. Realm balance is 2M, held total is 2M.
	println(tavernboard.TaskCount())
	println(tavernboard.HeldTotal())
	println(tavernboard.GetBalance())
	println(len(tavernboard.ListTasksByStatus("completed")))
	println(len(tavernboard.ListTasksByStatus("open")))
}

// Output:
// 2
// 2000000
// 2000000
// 1
// 1
