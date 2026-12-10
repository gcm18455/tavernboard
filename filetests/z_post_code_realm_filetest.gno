// PKGPATH: gno.land/r/demo/tavernboard/filetests/z_post_code_realm_filetest
package z_post_code_realm_filetest

import (
	"chain"
	"testing"

	"gno.land/r/demo/tavernboard"
)

// Regression test for the origin-send bypass (see effective-gno.md,
// "Verifying inbound Coin payments"): the caller here is this filetest
// package itself, a code realm, not a direct EOA call — so PostTask
// must refuse even though a send envelope is attached.
func init(cur realm) {
	coins := chain.NewCoins(chain.NewCoin("ugnot", 1000000))
	testing.IssueCoins(chain.PackageAddress("gno.land/r/demo/tavernboard"), coins)
	testing.SetOriginSend(coins)
	now := testing.GetContext().Time.Unix()
	tavernboard.PostTask(cross(cur), "Repaint the sign", "Sand and repaint.", now+3600)
}

func main() {
}

// Error:
// tavernboard: PostTask must be called directly by a user (maketx call)
