// PKGPATH: gno.land/r/demo/tavernboard/filetests/z_post_bad_title_filetest
package z_post_bad_title_filetest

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
	tavernboard.PostTask(cross(cur), "", "Sand and repaint.", now+3600)
}

func main() {
}

// Error:
// tavernboard: title must be 1-120 characters
