# 04: A switch naming a display that is not connected does nothing

**What to build:** See `../spec.md`, default 5 (taken by Claude while the owner slept, 2026-11-24). `WorkspaceState+Handle.swift` handles `.switchTo(_, display:)` and `.switchToNumber(_, display:)` with `connected(display) ?? targetDisplay`: a named display that is not connected (a bar pill built for a display since unplugged, a stale `koko://switch?display=` link, a CLI command whose display left between resolve and handle) switches the focused display instead. From now on a named display that is not connected changes nothing; only a nil display (a hotkey, a URL without `display=`, a menu row) uses the focused display.

**Blocked by:** 03

**Status:** ready-for-agent

- [ ] `.switchTo(ws, display: gone)` and `.switchToNumber(n, display: gone)` return no effects and change no state; with `display: nil` they act on `targetDisplay` as today (core tests in `FocusedDisplaySwitchTests`; the test "one naming a display that is gone acts as none" (~:260-274) is rewritten because the decision changed: say so in Comments).
- [ ] `koko://switch?number=N&display=<gone>` (AppDelegate URL path) changes nothing and logs one line naming the display (test where the URL parsing is tested, or the Engine/handler test that covers it).
- [ ] Audit the other events that take an optional display the same way (`grep -n "connected(" Sources/KokoCore/Workspace`): any that falls back to `targetDisplay` for a named display that is gone gets the same rule, with a test each, or a one-line note in Comments saying why it keeps the fallback.
- [ ] Docs: `docs/spec/bar-*.md` / `docs/spec/switching-and-show-all.md` / `docs/spec/displays.md`, wherever the fallback is described; `docs/spec/cli.md` if the CLI's reply for a display that left mid-command is described.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Keep `connected(_:)` itself; change the call sites to `display.map(connected)`-style logic so nil and gone are told apart.

## Comments
