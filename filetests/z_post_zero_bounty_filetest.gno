// PKGPATH: gno.land/r/demo/tavernboard/filetests/z_post_zero_bounty_filetest
package z_post_zero_bounty_filetest

import (
	"chain"
	"testing"

	"gno.land/r/demo/tavernboard"
)

func init(cur realm) {
	poster := address("g1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqluuxe")
	testing.SetRealm(testing.NewUserRealm(poster))
	testing.SetOriginCaller(poster)
	testing.SetOriginSend(chain.NewCoins())
	now := testing.GetContext().Time.Unix()
	tavernboard.PostTask(cross(cur), "Repaint the sign", "Sand and repaint.", now+3600)
}

func main() {
}

// Error:
// tavernboard: bounty must be positive ugnot attached with the call
