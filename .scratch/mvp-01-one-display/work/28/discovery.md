# Issue 28 discovery: no announcement before the first launch

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:4-5` — `handle(_:)`: add one gate before the `switch`.
- `Tests/KokoCoreTests/SendTests.swift:46` — the `// MARK: switchToNumber` section: one new reducer test.

## Plan

1. Test first: in `SendTests`, `switchToNumber(3)` on `WorkspaceState()` returns `[]` and leaves the state
   equal to `WorkspaceState()`. Today it returns `[.announce("No workspace 3")]`
   (`WorkspaceState+Send.swift:4-9`, no pre-launch guard), so it fails.
2. Fix: at the top of `handle`, before the first launch (`desk.active == nil`, which `Desk.swift:3` documents as
   "nil only before the first `launched` event"), every event except `.launched` returns `[]` and changes
   nothing. Shape:
   ```swift
   if desk.active == nil, !event.isLaunched { return [] }
   ```
   or a `guard case .launched = event` inside an `if desk.active == nil`. Pick whichever needs no new API on
   `Event` (an `if case .launched = event {} else if desk.active == nil { return [] }` style, or a `switch`).
3. Leave the per-rule `desk.active != nil` guards in place (Issue notes).

## Prior-art tests to copy

- `SwitchTests.swift:194` — `a switch before the first launch ... changes nothing`: `var unlaunched = WorkspaceState()`,
  `#expect(unlaunched.handle(...) == [])`, `#expect(unlaunched == WorkspaceState())`.
- `SendTests.swift:48` — the existing "no workspace" announcement test (name style, `expectInvariantsHold`).
  `expectInvariantsHold` is not called on the unlaunched state in the prior art; follow that.

## Risks

- An event before the launch that today changes state would now be dropped. Checked: `activate` needs a tracked
  window (none), `track(pointer)` with no windows leaves `drag` `.idle`, `quit`/`observe`/build mode/show all/
  switch already guard on `desk.active`. The Issue says the random sequences confirm the rest; the full suite
  (deliver) is the check.
- The Engine starts hotkeys before the launch; no Engine change is needed, the reducer drops the event.

## Defaults taken

- The new test lives in `SendTests` (the Issue's file list), not `SwitchTests`.
- `sendFrontWindow` before the launch already returns `[]` (its guard needs an active workspace); no extra test.
