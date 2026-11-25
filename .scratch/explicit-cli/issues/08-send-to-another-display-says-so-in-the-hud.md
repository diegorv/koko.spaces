# 08: A send to another display says so in the HUD

**Status:** resolved

**Blocked by:** 07

**What to build:** See `../spec.md`, owner decisions 2026-11-25 (default 8, HUD). Issue 06 made `koko send` add the message `"window <key> (<app>) moved to <display name>"` when the target workspace is shown on another display, but only in the CLI reply (`CommandResolver.swift`, the `send` messages); the send hotkeys (⌃⌥⌘⇧<n>) say nothing. From now on the send rule itself announces it, so the HUD shows it for the hotkey and the CLI alike, and the reply carries it once.

Multi-display: only exists with two or more displays; core and Engine tests on two displays. Not hand-checked on two monitors.

- [x] The core's send rule (`WorkspaceState+Send.swift`) returns `.announce("<app name or bundle id> moved to <display name>")` when the window lands on a display other than its own because the target workspace is shown there; no announce when the target is hidden or shown on the same display (core tests, hotkey and CLI events).
- [x] The resolver's own message for this case is removed; the reply's `messages` carry the announce once (EngineRequestTests, real run and dry run; the existing Issue 06 test changes because the text now comes from the core: say so in Comments).
- [x] The HUD shows it on a hotkey send (the test where `.announce` reaches the HUD, or the Engine test that covers hotkey announces).
- [x] Docs: `docs/spec/send-and-hotkeys.md` (the send rule), `docs/spec/cli.md` (`koko send` reply).
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Use the same display name as the HUD uses elsewhere (`Display.name`, else the key). The app's display name, if the core has it, reads better in a HUD than a bundle id; the core may only have the bundle id, in which case use it.

## Comments

- 2026-11-25, branch `issue/08-send-to-another-display-says-so-in-the-hud`: the core's send rule (`WorkspaceState+Send.swift`) now announces "<bundle id> moved to <display name>" (the display's name, else its key) when a send lands the window on another display, for the hotkey and both `koko send` forms; the resolver's own `movedLine` is gone, and the reply's `messages` carry the core's line once, dry run included. The Issue 06 test `EngineRequestTests."koko send to a workspace another display shows says the window moved there, dry run too"` changed because the text now comes from the core: "window <key> (com.apple.Terminal) moved to AW2724HF" became "com.apple.Terminal moved to AW2724HF" (the window key is dropped from the line; `acted.window` still names it). Docs: `docs/spec/send-and-hotkeys.md`, `docs/spec/cli.md` (now "and on a real run the HUD shows it"), `skills/koko/SKILL.md`. Tests: full suite at d7362e5f passed (swift test 429 + 1246 tests, bun test 305 pass, 1 skip, 0 fail, typecheck exit 0; log `test-logs/explicit-cli/08-deliver.log`). Review round 1: APPROVED (claude). Not hand-checked on two monitors.
  - not fixed (nit): `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:96`: the reflowed doc comment leaves "changes (`moveMember`). The" as a short line before "membership is per window"; rewrap the paragraph.
  These nits are not tracked further.
