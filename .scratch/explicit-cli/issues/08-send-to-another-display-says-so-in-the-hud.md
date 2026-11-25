# 08: A send to another display says so in the HUD

**Status:** ready-for-agent

**Blocked by:** 07

**What to build:** See `../spec.md`, owner decisions 2026-11-25 (default 8, HUD). Issue 06 made `koko send` add the message `"window <key> (<app>) moved to <display name>"` when the target workspace is shown on another display, but only in the CLI reply (`CommandResolver.swift`, the `send` messages); the send hotkeys (⌃⌥⌘⇧<n>) say nothing. From now on the send rule itself announces it, so the HUD shows it for the hotkey and the CLI alike, and the reply carries it once.

Multi-display: only exists with two or more displays; core and Engine tests on two displays. Not hand-checked on two monitors.

- [ ] The core's send rule (`WorkspaceState+Send.swift`) returns `.announce("<app name or bundle id> moved to <display name>")` when the window lands on a display other than its own because the target workspace is shown there; no announce when the target is hidden or shown on the same display (core tests, hotkey and CLI events).
- [ ] The resolver's own message for this case is removed; the reply's `messages` carry the announce once (EngineRequestTests, real run and dry run; the existing Issue 06 test changes because the text now comes from the core: say so in Comments).
- [ ] The HUD shows it on a hotkey send (the test where `.announce` reaches the HUD, or the Engine test that covers hotkey announces).
- [ ] Docs: `docs/spec/send-and-hotkeys.md` (the send rule), `docs/spec/cli.md` (`koko send` reply).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Use the same display name as the HUD uses elsewhere (`Display.name`, else the key). The app's display name, if the core has it, reads better in a HUD than a bundle id; the core may only have the bundle id, in which case use it.
