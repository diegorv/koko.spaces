# 03: ⌃⌥⌘→ and ⌃⌥⌘← reorder workspaces

**Status:** resolved

**Blocked by:** 01

**What to build:** See `../spec.md`. On the focused display's workspace, ⌃⌥⌘→ gives it the next number up and ⌃⌥⌘← the next number down; the workspace that held that number takes the old one. No window moves, no display changes what it shows, and ⌃⌥⌘<n>, the bar and the menu follow the new numbers. Everything kept by number follows the workspace. The CLI form is Issue 04.

Earlier design of the same feature: the archived MVP 05 Issue 02 "Reorder workspaces" (UX-6, OQ-10), where renumbering swaps two numbers; `docs/decisions/future-candidates.md:101` ranks "Swap two workspace numbers" Tier 2/3. This Issue is that rule, plus the gap rule below.

Multi-display: the rule is per workspace, not per display; only the choice of workspace uses the focused display. Covered by core tests with two displays; not hand-checked on two monitors.

- [x] New hotkeys `reorderWorkspaceRight`/`reorderWorkspaceLeft` in `HotkeySettings`, default ⌃⌥⌘→/⌃⌥⌘← (free since Issue 01), with Settings rows, `settings.json` keys and a test that the defaults bind no combination twice.
- [x] New `Event.reorderWorkspace(direction)` acting on the workspace shown on the focused display (`targetDisplay`). With number n and → (← mirrors it):
  - n+1 held by another workspace: the two exchange numbers.
  - n+1 free and ≤ 9 (a gap, e.g. 1, 2, 4 and → on 2): the workspace takes n+1; no other workspace changes.
  - n = 9 with →, n = 1 with ←, or no number: no state change, a HUD (`.announce`) "Already last", "Already first" or "<name> has no number".
  - `workspaces` stays sorted by number (unnumbered last, as today); `shown`, `previous`, `returning`, members and placements are unchanged; no `.restore`/park effect.
- [x] A default name follows the number: a workspace whose name is the default for its old number ("Workspace 2") gets the default for the new one ("Workspace 3"); a name the owner gave is kept. Both cases tested, for each side of an exchange.
- [x] Everything kept by number follows the workspace, written by the Engine in the same step as the event (`wroteSettings`, as `rule-set` and `prefer` do; the core only holds a copy that `appRulesChanged` overwrites): `UserSettings.appRules`, `preferredDisplays` and `variants` move from the old number to the new one, both sides of an exchange. EngineRequestTests (or the Engine's hotkey test) read `settings.json` after a reorder and after an exchange.
- [x] HUD after a change: "<name> is now <n>" naming the moved workspace, and for an exchange also the other ("Workspace 3 is now 2").
- [x] `EventLogLine` prints `reorderWorkspace right|left` (test); the random sequences (`RandomEvents`, `RandomSequenceTests` exhaustive switches, `RandomEngineRun`) draw the new event from their own generator with a guard counter, without shifting the seeds.
- [x] Docs: GLOSSARY ("Reorder"), `docs/spec/send-and-hotkeys.md` (hotkey table), `docs/spec/workspaces.md` (numbers), `docs/decisions/future-candidates.md:101` (now built), `KokoCommand.help` hotkey list if it has one.
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Hand check (owner)

With workspaces 1, 2, 3 on one display, show 2, press ⌃⌥⌘→: the bar reads 1, 3, 2 in that order with the same names, the HUD says "Workspace 2 is now 3 · Workspace 3 is now 2" (or the default names), no window moves, and ⌃⌥⌘3 shows the workspace you were on.

## Owner decisions, 2026-11-25


All seven answered with Claude's recommendation:

1. Rules, preferred displays and the `settings.json` names, zones and variants follow the workspace to its new number.
2. A default name ("Workspace 2") follows the number; a name the owner gave is kept.
3. A gap: the workspace takes the free number (1, 2, 4; → on 2 makes it 3; 4 is untouched).
4. → on 9, ← on 1, or an unnumbered workspace: nothing, with a HUD ("Already last", "Already first", no number). No wrap.
5. The hotkey reorders the workspace shown on the focused display.
6. A CLI command too: `koko renumber <workspace> <n>`, same rules as the hotkey.
7. A HUD after a reorder: "Workspace 3 is now 2".

## Notes


- Renumbering rules, preferred displays and variants is a settings write in the Engine in the same step as the core event (as `rule-set` and `prefer` do, `wroteSettings`); the core holds only a copy that `appRulesChanged` overwrites, so a core-only change is undone on the next settings send. `workspaces` is re-sorted by number.
- A `settings.json` that still binds ⌃⌥⌘→ to the old swap collides with the new defaults (`boundTwice` makes `LiveSettingsFile` fall back to all defaults): the owner resets hotkeys on install.
- Docs: GLOSSARY ("Reorder"), `docs/spec/send-and-hotkeys.md`, `docs/spec/displays.md`, `docs/decisions/future-candidates.md:101`.

## Comments

- 2026-11-25, branch `issue/03-arrows-reorder-workspaces`: ⌃⌥⌘→/⌃⌥⌘← reorder the workspace on the focused display (exchange with the neighbour or take a free number; default names, rules, preferred displays and variants follow the number; HUD names the change). Review round 1 CHANGES_REQUESTED (rules and preferred displays were renumbered from the core's copy, not the settings; fixed in the Engine). Review round 2 APPROVED with one docs nit, fixed in deliver (`classify-p.md` names the free-number case). Full suite at 2df91c17: swift test 1201 tests passed, e2e bun test 304 pass / 1 skip / 0 fail, typecheck exit 0.
