# 01: Show all has an explicit off

**Status:** ready-for-agent

**Blocked by:** none

**What to build:** See `../spec.md`, owner decision 1 (2026-11-25) and the answer of the same day that hotkeys still end show all. Today show all (`WorkspaceState+ShowAll.swift`) has no off: a switch, a move, `koko new`, `koko delete` and others end it as a by-product (`switchDesk` sets `desk.view = .normal`) and re-park every window. From now on:

- ⌃⌥⌘0 toggles: during show all it ends show all (every display re-asserted, the keyboard on the focused display's front window, not on a window just parked).
- `koko show-all --off` ends it; `koko show-all` during show all is `changed: false`; `--off` outside show all is `changed: false`.
- A CLI command that would move windows during show all is refused (`refused`, exit 4) with "show all is on; run koko show-all --off first": `switch`, `move-workspace`, `swap`, `new`, `delete`, `send`, `template`, `variant` (and `variant-delete` of the active variant), alongside `zone`, which is refused today. `focus`, `focus-display`, reads, rules, `rename`, `seat`/`unseat` (they move no window) are not refused.
- Hotkeys and menu rows (⌃⌥⌘<n>, ⌃⌥⌘N, ⌃⌥⌘B, send, the menu's switch rows) still end show all as today, and show a HUD "Show all ended".

Multi-display: show all and its end re-assert every display; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: `Event.showAll` during show all ends it (a new `endShowAll` rule, shared with `--off`), returning `reassertEveryDisplay()` and `focusEffect(on: targetDisplay)`. Tests in `ShowAllTests`; the existing "ending show all by switching to the active workspace keeps the keyboard on a parked window" expectation, if pinned, changes for the toggle only.
- [ ] Hotkey paths that end show all add `.announce("Show all ended")` (core test for a switch hotkey and ⌃⌥⌘N).
- [ ] CLI: `CommandRequest.showAll(off: Bool, …)`, the parser's `--off`; the refusals above in `CommandResolver` with and without `--dry-run`, no event sent (CommandResolverTests, EngineRequestTests, one parameterized test over the commands).
- [ ] Help, `docs/spec/switching-and-show-all.md` (how show all ends), `docs/spec/cli.md` (`koko show-all`, each refused command, exit codes), `skills/koko/SKILL.md` (the `showingAll` rule: run `koko show-all --off`, not a `switch`), `docs/spec/send-and-hotkeys.md` (⌃⌥⌘0 toggles), e2e driver.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
