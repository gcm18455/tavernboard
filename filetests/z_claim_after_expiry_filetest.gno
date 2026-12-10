// PKGPATH: gno.land/r/demo/tavernboard/filetests/z_claim_after_expiry_filetest
package z_claim_after_expiry_filetest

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

func init(cur realm) {
	coins := chain.NewCoins(chain.NewCoin("ugnot", 1000000))
	testing.IssueCoins(chain.PackageAddress("gno.land/r/demo/tavernboard"), coins)
	callAs(cur, poster)
	testing.SetOriginSend(coins)
	now := testing.GetContext().Time.Unix()
	id := tavernboard.PostTask(cross(cur), "Repaint the sign", "Sand and repaint.", now+3600)
	// 721 heights * 5 seconds = 3605 seconds: past the deadline.
	testing.SkipHeights(721)
	callAs(cur, worker)
	tavernboard.ClaimTask(cross(cur), id)
}

func main() {
}

// Error:
// tavernboard: task deadline has passed
