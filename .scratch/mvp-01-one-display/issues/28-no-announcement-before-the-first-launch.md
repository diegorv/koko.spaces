# 28: No announcement before the first launch

**What to build:** a ⌃⌥⌘ digit pressed while koko is still launching does nothing, instead of announcing "No workspace n" for a workspace that exists. Hotkeys start on the grant, before the launch has read the runtime state and scanned the windows; until `launched` is handled the state has no workspaces, and the switch-to-number rule announces that the workspace is missing. Every other rule already does nothing before the first launch, each with its own guard; this one has none.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Tests/KokoCoreTests/SendTests.swift

**Blocked by:** none

**Status:** resolved

**Notes:**

- Found by the MVP 01b architecture analysis on 2026-11-18, by reading the code: services start before the launch (Engine+Trust.swift:20-26, Engine+Launch.swift:19-28); `switchTo(number:)` has no pre-launch guard (WorkspaceState+Send.swift:4-9); the other rules guard on `desk.active != nil` one by one (WorkspaceState+Observed.swift:19, +BuildMode.swift:11, +ShowAll.swift:10, +Relaunch.swift:123, +Switch.swift:23 and :39). EngineHotkeyTests waits for the launch first, so the race is never exercised.
- **Test first**: a reducer test that `switchToNumber(3)` on a state before its first launch returns no effects. Run it and see it fail.
- **Fix**: one gate at the top of `handle`: before the first launch (`desk.active == nil`), every event except `launched` returns no effects and changes nothing. Leave the per-rule guards in place: removing them is the architecture work's call, not this Issue's.
- This changes behaviour on purpose only for that announcement; every other event already changes nothing before the first launch, which the existing tests and the random sequences confirm.

**Rules:** SW-23, SW-40.

- [x] A failing reducer test shows the announcement before the first launch.
- [x] With the gate it passes; every existing test passes unchanged.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/28-no-announcement-before-the-first-launch`: `handle` now drops every event but `launched` before the first launch (`desk.active == nil`), so a ⌃⌥⌘ digit pressed while koko is launching announces nothing; per-rule guards left in place. New test in `SendTests.swift` (red against main, green with the gate). Typecheck and lint pass; full suite `swift test` exit 0 (139 tests in 28 suites and 285 tests in 34 suites, all passed). Review round 1: APPROVED (one nit on `expectInvariantsHold`, left as the review advised).
