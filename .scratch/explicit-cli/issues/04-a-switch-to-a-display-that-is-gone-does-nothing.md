# 04: A switch naming a display that is not connected does nothing

**What to build:** See `../spec.md`, default 5 (taken by Claude while the owner slept, 2026-11-24). `WorkspaceState+Handle.swift` handles `.switchTo(_, display:)` and `.switchToNumber(_, display:)` with `connected(display) ?? targetDisplay`: a named display that is not connected (a bar pill built for a display since unplugged, a stale `koko://switch?display=` link, a CLI command whose display left between resolve and handle) switches the focused display instead. From now on a named display that is not connected changes nothing; only a nil display (a hotkey, a URL without `display=`, a menu row) uses the focused display.

**Blocked by:** 03

**Status:** resolved

- [x] `.switchTo(ws, display: gone)` and `.switchToNumber(n, display: gone)` return no effects and change no state; with `display: nil` they act on `targetDisplay` as today (core tests in `FocusedDisplaySwitchTests`; the test "one naming a display that is gone acts as none" (~:260-274) is rewritten because the decision changed: say so in Comments).
- [x] `koko://switch?number=N&display=<gone>` (AppDelegate URL path) changes nothing and logs one line naming the display (test where the URL parsing is tested, or the Engine/handler test that covers it).
- [x] Audit the other events that take an optional display the same way (`grep -n "connected(" Sources/KokoCore/Workspace`): any that falls back to `targetDisplay` for a named display that is gone gets the same rule, with a test each, or a one-line note in Comments saying why it keeps the fallback.
- [x] Docs: `docs/spec/bar-*.md` / `docs/spec/switching-and-show-all.md` / `docs/spec/displays.md`, wherever the fallback is described; `docs/spec/cli.md` if the CLI's reply for a display that left mid-command is described.
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Keep `connected(_:)` itself; change the call sites to `display.map(connected)`-style logic so nil and gone are told apart.

## Comments

- Build (2026-11-25): `FocusedDisplaySwitchTests."a switch naming a display shows the workspace there, and one naming a display that is gone acts as none"` is rewritten as "a switch naming a display shows the workspace there, one naming none the focused display, and one naming a display that is gone changes nothing" (both `switchTo` and `switchToNumber`), because the decision changed (spec default 5). `NewWorkspaceTests."createWorkspace with no display, or one that is not connected, uses the target display"` is split the same way.
- Audit: `createWorkspace` gets the same rule (`koko new` alone sends it). `focusDisplay` already did nothing. `delete` keeps the fallback: a Delete confirmed in the alert still deletes after the alert's display is unplugged; the display only picks where a hidden workspace's windows go.
- Log: the Engine's one `events` line per event says `not connected` after the display key of a switch or focus-display naming a display that is gone (`EventLogLine.processed`); no extra line.
- Not changed: a malformed `display=` value still counts as no display (`SwitchURL.display` gives nil).
- Random sequences: with gone acting as nothing, seed 1 lost its only `spreads` and `accordionRelayouts` (the gone draws had acted as none and now changed what followed). `RandomEvents.switchDisplay` no longer draws a gone display (that band now gives nil, which is what gone meant before, so the old sequences are drawn again); a switch by id or number or `koko new` naming a gone display comes from its own generator (`goneDisplays`), drawn first in `hotkeyPress` so its step takes no other draw. `RandomSequenceTests` records an issue when such an event changes anything, and guards `goneDisplayEvents > 0`. No threshold or seed changed. Checked red: with main's handler it records 76 issues.
- Deliver (2026-11-25, branch `issue/04-a-switch-to-a-display-that-is-gone-does-nothing`): a switch by id or number, or `koko new`, naming a display that is not connected now changes nothing and the events line says `not connected`. Fixes after round 1: the e2e event fixtures carry the new log lines, the bar-bridge doc states the no-op is only tested in core and Engine, and the stale `SwitchTests` case expecting the old fallback was dropped. Full suite at e3071ff passed (swift test 408 + 1173 passed; bun test 303 pass, 0 fail; typecheck clean). Reviews: round 1 APPROVED, round 2 APPROVED.
