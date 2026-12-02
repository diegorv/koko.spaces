VERDICT: APPROVED

Re-review, round 2, of the fix commit 41264512 (`git diff 80ecbc63..HEAD`) against review.md and Issue 01.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `e2e/native/kh/Windows.swift:89-94`: `enclosingBundle(ofExecutable:)` takes the last folder ending in `.app`, `.appex` or `.xpc` (executable dropped), so the innermost bundle wins. No `enclosingApp` reference is left in `e2e/native` or `e2e/src`. `kh selftest` (`SelfTest.swift:439-453`) gained a Photos `PhotosReliveWidget.appex` row and a Dock `DockHelper.xpc` row; with the old `.app`-only rule each would return the host `.app`, so they can fail. The bundle ids behind those paths are real here: `DockHelper.xpc` Info.plist gives `com.apple.dock.helper`, `PhotosReliveWidget.appex` gives `com.apple.Photos.PhotosReliveWidget`. The old three rows (main executable, Chrome helper `.app`, bare `/usr/libexec/universalaccessd` → nil) are kept unchanged apart from the rename. |

## Acceptance criteria

- [met] When `NSRunningApplication` gives no bundle id for a pid, kh takes it from the innermost `.app` enclosing the process's executable path (a helper app gives its own id, as `NSRunningApplication` does), and gives null only when there is none. — `bundleOf` (`Windows.swift:71-80`) still falls back to `proc_pidpath` → `enclosingBundle` → `Bundle(path:)?.bundleIdentifier`. For an executable inside a plain `.app` the result is the same as before; the fix also stops at an inner `.appex`/`.xpc`, which gives that process its own id as `NSRunningApplication` does, matching the criterion's intent ("gives its own id"). Null still only when no bundle encloses the path.
- [met] `kh selftest` has rows for the path-to-bundle part: an app's main executable, a helper inside a nested `.app`, a bare binary outside any `.app`. — `SelfTest.swift:439-453` keeps all three rows and adds the `.appex` and `.xpc` rows; relay record `.build/kh selftest` (cwd `e2e`) exit 0 at this HEAD, after `bun run e2e:build` exit 0.
- [not met] `desk.owner-windows-still` does not FAIL on koko's border in live zones-01 runs (live, after the merge). — owner-only: needs zones-01 run live on the owner's idle Mac after the merge; no agent can run it. Does not hold back APPROVED.

## Checks

- Typecheck `swift build --build-tests && scripts/lint.sh` (under `relay timeout 540`): exit 0, run by me.
- `e2e/src/drivers/kh.test.ts`: passed at this tree, relay record: `bun test src/drivers/kh.test.ts` (cwd `e2e`, exit 0).
- `kh selftest`: passed at this tree, relay record: `.build/kh selftest` (cwd `e2e`, exit 0); kh compile: relay record `bun run e2e:build` (cwd `e2e`, exit 0).
- Test files: 1 cited from records, 0 run by me. No command was stopped at its bound. The full suite is the ship driver's.
- Scope: the fix touches only `e2e/native/kh/{Windows,SelfTest}.swift` and the workflow's review.md. No test weakened or removed; no scope creep.

## Findings

None.
