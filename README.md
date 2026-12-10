# Tavern Board — Gno Realm

An on-chain bounty board for Gno.land, built for the **Gnome Tavern
hackathon** ([DoraHacks](https://dorahacks.io/hackathon/gnome-tavern/detail),
$40,000 GNOT prize pool, submissions close 2026-12-18 01:00 UTC).

Anyone posts a task and escrows a GNOT bounty with it; someone else
claims it; the poster confirms completion and the bounty is paid to the
claimer. The poster can cancel an unclaimed task for a full refund, or
reclaim the bounty of a claimed task whose deadline passed without
completion.

**Status (2026-12-10):** 19/19 tests pass (`gno test`, verified locally
with Gno v1.8.0). Deployed to the Onyx testnet:
https://onyx.testnets.gno.land/r/g1hyl3d6lxevpapq402f8ve6rqrc9rv8gusy0hgf/tavernboard
(deployment tx `/2tuE1qshlPw32jjSaVgW3ewOoFYbnlFJJhtv552Hws=`, block
1759454). Demo video:
https://raw.githubusercontent.com/gcm18455/tavernboard/main/demo/tavernboard-demo.mp4
(also on the repo's blob page:
https://github.com/gcm18455/tavernboard/blob/main/demo/tavernboard-demo.mp4).

Original work written for the hackathon. No code was copied from any
existing realm (boards, questboard, cellar_cask, or other entries); API
usage follows the official Gno docs and the v1.8.0 stdlib (see
"API sources" below).

## Lifecycle

```
Open -> Claimed -> Completed   (bounty paid to claimer)
Open -> Cancelled              (full refund to poster)
Claimed -> Reclaimed           (full refund to poster, only after deadline)
```

Completion stays possible after the deadline: the poster decides whether
late work still deserves the bounty. An open task that expired is
refunded through `CancelTask`, not `ReclaimTask`.

## Functions

| Function | Who | What |
|---|---|---|
| `PostTask(cur realm, title, description string, deadline int64) int64` | anyone (direct user call) | Posts a task, escrows the attached ugnot as bounty. Returns the task id. |
| `ClaimTask(cur realm, id int64)` | anyone except the poster | Claims an open, unexpired task. |
| `CompleteTask(cur realm, id int64)` | poster only | Confirms completion, pays the bounty to the claimer. |
| `CancelTask(cur realm, id int64)` | poster only | Cancels an open task, refunds the full bounty. |
| `ReclaimTask(cur realm, id int64)` | poster only | Refunds the bounty of a claimed, expired task. |
| `GetTask(id int64) (Task, bool)` | anyone | One task, plus whether it exists. |
| `ListTasks() []Task` | anyone | All tasks in posting order. |
| `ListTasksByStatus(status string) []Task` | anyone | Tasks by status name: `open`, `claimed`, `completed`, `cancelled`, `reclaimed`. |
| `TaskCount() int64` | anyone | Number of tasks ever posted. |
| `HeldTotal() int64` | anyone | Ugnot currently escrowed across open and claimed tasks. |
| `GetBalance() int64` | anyone | The realm's actual ugnot bank balance. |
| `RealmAddress() address` | anyone | The realm's address (where bounties are escrowed). |
| `Render(path string) string` | anyone | gnoweb board. `""` lists all tasks, `"/<id>"` shows one. |

Rules enforced by every state-changing function (validation failures
panic, which rolls the whole transaction back, including any attached
coins — a failed call can never strand funds in the realm):

- `PostTask` only accepts a **direct user call** (`maketx call`) and a
  **positive ugnot** bounty attached with the call, with no other denom
  attached. Title 1–120 chars, description at most 1000 chars,
  deadline must be in the future (unix seconds).
- The poster cannot claim their own task; an expired task cannot be
  claimed; a task can only be claimed once.
- `CompleteTask` / `CancelTask` / `ReclaimTask` only accept the poster.
- Payouts and refunds always go to the address recorded on the task
  (claimer or poster) — the caller authorizes the move but can never
  redirect it.

## Money and security notes

- The bounty is the ugnot attached to the `PostTask` call
  (`gnokey maketx call -send <bounty>ugnot`). The chain credits the
  send to the realm; the realm only records the amount.
- `PostTask` pairs two checks, exactly as the official guide prescribes
  (docs/resources/effective-gno.md, "Verifying inbound Coin payments"):
  `cur.Previous().IsUserCall()` (not `IsUser()`, which also accepts
  `maketx run` ephemeral realms that can pre-consume the envelope) plus
  the `unsafe.OriginSend()` amount check. Either check alone is
  bypassable; together they guarantee the envelope really landed here.
- Payouts use a `BankerTypeRealmSend` banker, which can only send from
  the realm's own address. Balances are read with
  `banker.NewReadonlyBanker().GetCoin(addr, "ugnot")`, never with
  `GetCoins(...).AmountOf(...)` (whose cost a third party could inflate
  by sending the address a new denom).
- Caller identity always comes from `cur.Previous()` in crossing
  functions, never from `unsafe.PreviousRealm()` (stack-walking).
- `Render` sanitizes user-supplied titles and descriptions
  (markdown-special characters become spaces) so board content cannot
  smuggle in links, images, or headers.
- No randomness is used anywhere. Deadlines are unix seconds from
  `time.Now().Unix()`.

## Local testing

Prerequisites: the Gno v1.8.0 toolchain and a Gno source checkout for
`GNOROOT` (the precompiled `gno` binary resolves its stdlib through it).

```sh
# 1. Install the precompiled toolchain (gno, gnokey, gnodev, gnoweb)
curl -fsSL https://raw.githubusercontent.com/gnolang/gno/master/misc/install.sh | sh -s -- --version v1.8.0
export PATH="$HOME/.gno/bin:$PATH"

# 2. Check out the Gno source for GNOROOT (sparse, stdlib only is enough)
git clone --depth 1 --branch v1.8.0 --filter=blob:none --sparse https://github.com/gnolang/gno.git gnoroot
cd gnoroot && git sparse-checkout set gnovm/stdlibs examples && cd ..
export GNOROOT="$PWD/gnoroot"

# 3. Run fmt + lint + tests from this repo's root
./run-tests.sh
```

Or manually, from this directory (with `PATH` and `GNOROOT` set):

```sh
gno fmt ./...
gno lint ./...
gno test ./...        # unit tests + filetests
```

An empty `gnowork.toml` sits next to `gnomod.toml` so the filetests can
import this realm by its on-chain path and resolve it to the local
directory instead of trying to download it as a remote module.

### How the tests work

- `tavernboard_test.gno` — happy paths with the simulated test
  environment: post escrow (realm balance and held total), claim,
  completion payout (claimer balance up, realm balance down), cancel
  refund, expiry reclaim (time travel via `testing.SkipHeights`, 5
  seconds per height), list/query/render.
- `filetests/z_*_filetest.gno` — rejection paths as golden filetests.
  Each one drives the real crossing functions (with a simulated user
  caller via `testing.SetRealm(testing.NewUserRealm(...))`) and asserts
  the panic with an `// Error:` directive: zero bounty, code-realm
  caller (the origin-send bypass regression), past deadline, empty
  title, double claim, claiming your own task, claiming after expiry,
  completion by a non-poster, completion of an unclaimed task, cancel
  of a claimed task, cancel by a non-poster, reclaim before expiry,
  reclaim of an unclaimed task, unknown task id — plus one end-to-end
  flow golden test (`// Output:`).

Why filetests for the rejections: a panic raised inside a crossing
call (`fn(cross(cur))`) cannot be recovered by a deferred `recover()`
in a `_test.gno` test — the GnoVM lets it escape to the test runner.
The filetest `// Error:` directive is the sanctioned way to assert
those panics; the `_test.gno` file covers everything that does not
panic. (`recover()` does work for non-crossing calls, as the probe
verified.)

## Deploying

Deployed to the Onyx testnet on 2026-12-10:
https://onyx.testnets.gno.land/r/g1hyl3d6lxevpapq402f8ve6rqrc9rv8gusy0hgf/tavernboard
(chain `onyx-1`, path
`gno.land/r/g1hyl3d6lxevpapq402f8ve6rqrc9rv8gusy0hgf/tavernboard`).
Deployment tx hash (base64)
`/2tuE1qshlPw32jjSaVgW3ewOoFYbnlFJJhtv552Hws=`
(hex `ff6b6e135aac8653f0df68e349a5605b77b03a81586e794524986dbf9e761f0b`),
block height 1759454, gas used 17,352,715.

To deploy your own copy under a different namespace:

1. Pick your namespace. The simplest is your own address-based
   namespace, `gno.land/r/<your-g1-address>/tavernboard` — every
   account gets one and only that account can deploy under it
   (a named namespace needs on-chain registration first).
2. Change the module path in `gnomod.toml` **and** the `realmPath`
   constant in `tavernboard.gno` to the same value — the two must match
   (the constant is how read-only queries find the realm's address).
3. Deploy with `gnokey maketx addpkg -pkgpath <path> -pkgdir . ...`
   (see docs.gno.land "Getting started", step 4). You need testnet
   GNOT from the Onyx faucet (https://faucet.gno.land) for gas and the
   storage deposit; no other registration is needed to build and test
   locally.

## Known limitations

- Deadlines are absolute unix seconds supplied by the poster; there is
  no "duration from now" helper and no on-chain clock other than block
  time (about 5 seconds per block on Gno.land).
- If the poster never confirms completion and never reclaims, a claimed
  task's bounty stays escrowed indefinitely; there is no third-party
  arbitration or auto-payout.
- A completed task's payout goes to the claimer recorded at claim time;
  there is no way to change the claimer afterwards.
- `GetBalance()` can exceed `HeldTotal()` if anyone sends ugnot to the
  realm without posting a task; that stray balance is not tracked as
  any task's bounty and no function spends it.
- `Render` shows the deadline as a raw unix timestamp (no date
  formatting) and lists tasks in posting order with no pagination.

## API sources (verified against Gno v1.8.0)

- Getting started / realms / testing guides: https://docs.gno.land/builders/getting-started/ , https://docs.gno.land/resources/gno-testing/
- Payment verification pattern: `docs/resources/effective-gno.md`,
  "Verifying inbound Coin payments", in the v1.8.0 repo
  (IsUserCall + OriginSend, paired); security rules in the repo's
  `AGENTS.md` and `docs/resources/gno-security-guide.md`
- Exact API signatures read from the v1.8.0 stdlib in the local
  `gnoroot` checkout: `gnovm/stdlibs/chain/banker/banker.gno`
  (`Banker` interface, `BankerTypeRealmSend`, `NewBanker`,
  `NewReadonlyBanker`), `gnovm/stdlibs/chain/coins.gno` (`Coin`,
  `Coins`, `AmountOf`), `gnovm/stdlibs/chain/runtime/unsafe/unsafe.gno`
  (`OriginSend`), `gnovm/stdlibs/chain/runtime/frame.gno`
  (`Realm.IsUserCall`), `gnovm/tests/stdlibs/testing/context_testing.gno`
  (`SetRealm`, `NewUserRealm`, `SetOriginCaller`, `SetOriginSend`,
  `IssueCoins`, `GetContext`, `SkipHeights`)
- Reference for realm shape only (API usage, not code): the boards demo
  realm (`gno.land/r/demo/boards`, `examples/gno.land/r/demo/boards`
  in the repo) and its filetests (`examples/gno.land/r/archive/boards/filetests/`)
  for the `init(cur realm)` + `testing.SetRealm` + `// Error:` patterns.
