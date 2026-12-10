// PKGPATH: gno.land/r/demo/tavernboard/filetests/z_unknown_task_filetest
package z_unknown_task_filetest

import (
	"chain"
	"testing"

	"gno.land/r/demo/tavernboard"
)

var worker = address("g1qyqszqgpqyqszqgpqyqszqgpqyqszqgpp0aavc")

func init(cur realm) {
	testing.SetRealm(testing.NewUserRealm(worker))
	testing.SetOriginCaller(worker)
	testing.SetOriginSend(chain.NewCoins())
	tavernboard.ClaimTask(cross(cur), 999)
}

func main() {
}

// Error:
// tavernboard: task not found
