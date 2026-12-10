// PKGPATH: gno.land/r/demo/tavernboard/filetests/z_post_past_deadline_filetest
package z_post_past_deadline_filetest

import (
	"chain"
	"testing"

	"gno.land/r/demo/tavernboard"
)

func init(cur realm) {
	poster := address("g1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqluuxe")
	coins := chain.NewCoins(chain.NewCoin("ugnot", 1000000))
	testing.IssueCoins(chain.PackageAddress("gno.land/r/demo/tavernboard"), coins)
	testing.SetRealm(testing.NewUserRealm(poster))
	testing.SetOriginCaller(poster)
	testing.SetOriginSend(coins)
	now := testing.GetContext().Time.Unix()
	tavernboard.PostTask(cross(cur), "Repaint the sign", "Sand and repaint.", now-1)
}

func main() {
}

// Error:
// tavernboard: deadline must be in the future
