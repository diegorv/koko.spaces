# 04 discovery: kh, the Swift hands

Builds on `work/01/` (`core/proc.ts` `Proc.run`, `core/guard.ts` `classify`, `core/clock.ts` `FakeClock`) and `work/03/` (fake `Proc` pattern of `drivers/koko.test.ts`). Only what differs is listed.

## Files that change

- New, as the Issue's **Files**: `e2e/native/kh/*.swift` (13 files), `e2e/src/build-native.ts` (+test), `e2e/src/drivers/kh.ts` (+test), `e2e/src/drivers/kh-types.ts`.
- `e2e/package.json:5-10`: `"e2e:build": "bun src/build-native.ts"`.
- `e2e/src/core/guard.ts:118` (before the final allow): `swiftc` only in the exact build shape (`-O -o <e2e>/.build/<name> <e2e>/native/<name>/*.swift`), and `kh` only with a known `<group> <sub>`; tests in `guard.test.ts`.
- `e2e/src/run.ts:101-105` (after the gate): the one `ensureNative()` call, through an optional `MainDeps.ensureNative` seam; `run.test.ts` `setup()` passes a no-op.
- `scripts/smoke/{probe,ax,drag,pointer}.swift:1`: the marker line.

## Plan (one commit each, test first)

1. Swift pure tables + `selftest` + `main` dispatch/usage (`Json`, `KeyCodes`, `Guard`, `DragPlan`, `Grab` pure part, `SelfTest`, `main`), built by hand with `swiftc`: selftest red first, then green.
2. Live Swift parts: `Release` (posting, held state, signals, atexit), `Session`, `Keys`, `Mouse`, `Windows`, `Grab` live, `Displays`. Verified only by compiling and by `kh selftest` / usage exits (the relay posts nothing).
3. `guard.ts` classification (test first).
4. `build-native.ts` stamp + `ensureNative` + `nativeStamp` (test first, temp dir, fake Proc), `package.json`, `run.ts`.
5. `kh-types.ts` + `kh.ts` (test first, fake Proc): argv, outcomes, release-all, arming gate, inFlight.
6. Smoke marker lines; `swiftc -typecheck` each.

## Defaults taken (beyond the Issue's own)

- `ensureNative` is reached through `MainDeps.ensureNative` (default: the real one), so `bun test`'s live-path tests never run `swiftc`; the call itself is still the one line after the gate.
- `kh keys post` takes exactly one of `--expect-window`/`--global`, or `--pid` alone or with `--expect-window` (the `{ pid }` press target has no window). A pid post still runs the non-global focus rules (protected or unreadable focus refuses).
- A pid-posted combo with ⌃⌥⌘ is a usage error (no refusal code fits, and it can never work); `post` refuses `return`/`esc` with `hid_return_esc` before anything else.
- `HotkeyArming.reassert` returns `null` for a display whose workspace has no number; that refuses arming. A global press whose `expectLine` is not seen throws `KhRefused("hotkeys_not_armed")` and disarms.
- `press` of `return`/`esc` throws `KhRefused("hid_return_esc")` in `kh.ts` before any spawn. A timeout or a signal exit throws `KhFailed` (`timedOut`); any other exit is `KhHarnessBug`.
- Title-bar grab candidates: y outer (close-button midY first, then +6/+12/+20), x inner (50/35/65/20/80 %). Allowed hit roles: AXWindow (the target), AXToolbar, AXGroup, AXStaticText; any other role is refused (never guess).
- Edge "visible span": the edge clipped to the active display it overlaps most.
- Shift phases alternate from `down`, fractions strictly rising in [0, 1); every segment (from step 0, between toggles, and the last one through the dwell) must be ≥ 150 ms.
- Issue 02's review comment (scenario and step in the owner reason) stays open: this Issue does not wire the input driver into the runner (Issue 05 does).

## Risks

- No live event is posted in the relay: posting, AX, grab and drag code is compile-checked only until Issue 07's probe run. Key names `CGSSessionScreenIsLocked`, `GloballyEnabled` are from memory.
- Signal release runs on a dispatch queue while the main thread sleeps; a race with a post in flight can leave a key-up posted twice (harmless).
