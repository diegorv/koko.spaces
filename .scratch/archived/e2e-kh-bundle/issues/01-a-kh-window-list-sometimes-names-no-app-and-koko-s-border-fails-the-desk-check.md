# 01: A kh window list sometimes names no app, and koko's border then fails the desk check

**What to build:** `desk.owner-windows-still` never FAILs on koko's own focus border. kh names a window's app every time: when `NSRunningApplication(processIdentifier:)` gives no bundle id, kh takes it from the process's executable path instead, from the identifier of the innermost `.app` bundle that encloses it. That covers every kh reply that carries a `bundle`, not only `windows list`. A process with no enclosing `.app` keeps `bundle: null` as today.

Live zones-01 runs on 2026-12-02 (koko 0.2.709-0354a05, the MacBook left of the AW2724HF) after e2e-zones-drag Issue 02's merge:

- 20261202-113249-545378a, step 5: "an unknown app (no bundle id) window 4848 moved: x -738, y 199, 741 × 884: x +149 pt, width -149 pt".
- 20261202-114810-05e52ee, step 4: the same text for window 4952.
- 114517, 115124 and 115439 passed that check.

Both windows sit 3 pt around Chrome-A, which is where koko's focus border sits. The desk oracle skips koko's windows by bundle id (`dev.diegorv.koko-spaces`). A tracked window gets its bundle id from `koko state`, but the border is not tracked, so its bundle id comes only from kh. It is also the only untracked window on the desk that moves during zones-01, which is why it is the one that FAILs.

In 115439, a temporary wrapper around `e2e/.build/kh` logged each of the harness's 68 `windows list` replies. One reply, at 14:56:12 (a 60 ms call made for a desk check, at the same moment as a `kh displays`), had `bundle: null` for every window of every app: Chrome, Claude, Herdr, T3 Code, WhatsApp, GitHub Desktop and koko's border. In the other 67, every on-screen layer-0 window had its bundle id. kh takes the bundle id from `NSRunningApplication(processIdentifier:)` and caches it per pid for the call, so in that process the lookup returned nil for every pid. The oracle FAILs once two desk checks in a row get such a list and the border moved between them.

The same lookups did not fail in other conditions. 80 `kh windows list` calls, 8 at a time, on the idle desk, and a watcher calling it every second during runs 114517, 114810 and 115124, never got a null bundle for an on-screen window. Why the lookups fail in one process is not known.

Displays: seen with two displays; nothing suggests it depends on them.

The owner chose the fallback on 2026-12-02. Why the lookup fails is left open, and the fix does not wait for it.

The relay build cannot read windows or other processes. The pure part, from an executable path to its enclosing `.app` bundle, gets rows in `kh selftest`, which the build runs. The live part, zones-01 on the owner's Mac (it needs the Mac idle), is checked after the merge.

**Blocked by:** none

**Status:** resolved

- [x] When `NSRunningApplication` gives no bundle id for a pid, kh takes it from the innermost `.app` enclosing the process's executable path (a helper app gives its own id, as `NSRunningApplication` does), and gives null only when there is none.
- [x] `kh selftest` has rows for the path-to-bundle part: an app's main executable, a helper inside a nested `.app`, a bare binary outside any `.app`.
- [x] `desk.owner-windows-still` does not FAIL on koko's border in live zones-01 runs (live, after the merge).

E2E: zones-01

## Comments

- 2026-12-02: found while checking e2e-zones-drag Issue 02 live.

- 2026-12-02, branch `issue/01-a-kh-window-list-sometimes-names-no-app-and-koko-s-border-fails-the-desk-check`: docs(e2e-kh-bundle): Issue 01 discovery; fix(e2e): kh names an app from its executable's .app when NSRunningApplication gives no bundle id; fix(e2e): every kh reply with a bundle takes it through the executable fallback; docs(e2e-kh-bundle): Issue 01 review; fix(e2e): kh's bundle fallback also takes an enclosing .appex or .xpc; docs(e2e-kh-bundle): Issue 01 re-review round 2. Deliver: Review round 1 (claude, .scratch/e2e-kh-bundle/work/01/review.md): APPROVED, with 1 minor finding, which this fix round fixed. Fixed, finding 1 (minor, e2e/native/kh/Windows.swift:90): the fallback matched only `.app` folders. An app extension or XPC service then got its host app's id, for example DockHelper.xpc gave com.apple.dock. `enclosingApp` is renamed `enclosingBundle` and now takes the innermost `.app`, `.appex` or `.xpc` folder, so these processes get their own id, as NSRunningApplication gives it. DockHelper.xpc's Info.plist gives com.apple.dock.helper. Bare daemons outside any bundle still get null. `kh selftest` gained two rows: a Photos `.appex` inside Photos.app, and Dock's DockHelper.xpc. Both failed before the change, giving the host `.app`, and both pass after it. This widens the Issue's "innermost .app" rule to these two bundle kinds. The change is recorded under "## Resolution" in the review file. Checks: - kh build: exit 0 - `.build/kh selftest`: 300 cases, 0 failed - `bun test src/drivers/kh.test.ts`: 20 pass, 0 fail - `swift build --build-tests && scripts/lint.sh`: exit 0 Not checked: the live zones-01 criterion is still only the owner's to check after the merge. Tests: exit=0 at 0a5098a6 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/e2e-kh-bundle/01-deliver.log). Reviews: round 1: APPROVED (.scratch/e2e-kh-bundle/work/01/review.md, by claude); round 2: APPROVED (.scratch/e2e-kh-bundle/work/01/review-2.md, by claude).
- 2026-12-02, live after the merge (366186bb), kh rebuilt from main (selftest 300 cases): zones-01 runs 20261202-123906-a76ea74, 125001 and 125303. `desk.owner-windows-still` passed all 9 times in each run, and no report names an app with no bundle id. The build also takes the innermost `.appex` or `.xpc` folder, not only `.app` (work/01/review.md, Resolution). The runs FAILed c3, c5, c7 or c8 on event lines another session's `swift test` logged under koko's subsystem, not on this change (e2e-events-source Issue 01).
