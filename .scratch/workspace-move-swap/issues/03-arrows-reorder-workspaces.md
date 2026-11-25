# 03: ⌃⌥⌘→ and ⌃⌥⌘← reorder workspaces

**Status:** needs-info

**Blocked by:** 01

**What to build:** See `../spec.md`. Owner's idea (2026-11-24): on workspace 2, ⌃⌥⌘→ makes it 3 and the old 3 becomes 2; ⌃⌥⌘← the other way. The bar and the menu label already list workspaces by number, left to right, so the arrow moves the workspace along that order. Claude's reading, to confirm: no window and no display changes, and ⌃⌥⌘<n> follows the new numbers.

Earlier design of the same feature: the archived MVP 05 Issue 02 "Reorder workspaces" (UX-6, OQ-10), whose rule was that renumbering swaps two numbers and an unnumbered workspace given a taken number takes it while the other loses its number; `docs/decisions/future-candidates.md:101` ranks "Swap two workspace numbers" Tier 2/3. Reconcile with it.

## Questions for the owner (Claude's recommendation in brackets)

1. Everything kept by workspace number: app rules (`appRules`), preferred displays (`preferredDisplays`) and the `settings.json` copy of each numbered workspace's names, zones and variants (`UserSettings.variants`). Does all of it follow the workspace, renumbered with it? [Yes, all of it.]
2. Default names: does a workspace still named "Workspace 2" become "Workspace 3"? [Yes for default names only; a name the owner gave is kept.]
3. A gap (workspaces 1, 2, 4; ⌃⌥⌘→ on 2): take the free 3, or exchange with 4? [Take 3.]
4. At 9 with →, or 1 with ←: nothing and a HUD ("Already last"/"Already first"), no wrap. An unnumbered workspace: nothing and a HUD. [As stated.]
5. Which workspace is reordered: the one shown on the focused display? [Yes.]
6. A CLI command too (e.g. `koko renumber <workspace> <n>`, explicit target number)? [Yes.]
7. A HUD after a reorder, e.g. "Workspace 3 is now 2"? [Yes.]

## Owner decisions, 2026-11-25

All seven answered with Claude's recommendation:

1. Rules, preferred displays and the `settings.json` names, zones and variants follow the workspace to its new number.
2. A default name ("Workspace 2") follows the number; a name the owner gave is kept.
3. A gap: the workspace takes the free number (1, 2, 4; → on 2 makes it 3; 4 is untouched).
4. → on 9, ← on 1, or an unnumbered workspace: nothing, with a HUD ("Already last", "Already first", no number). No wrap.
5. The hotkey reorders the workspace shown on the focused display.
6. A CLI command too: `koko renumber <workspace> <n>`, same rules as the hotkey.
7. A HUD after a reorder: "Workspace 3 is now 2".

Next: rewrite this Issue with an acceptance checklist and set it ready.

## Notes for when it is answered

- Renumbering rules, preferred displays and variants is a settings write in the Engine in the same step as the core event (as `rule-set` and `prefer` do, `wroteSettings`); the core holds only a copy that `appRulesChanged` overwrites, so a core-only change is undone on the next settings send. `workspaces` is re-sorted by number.
- New defaults collide with a `settings.json` that still binds ⌃⌥⌘→ to something else (`boundTwice` makes `LiveSettingsFile` silently fall back to all defaults): the owner resets hotkeys on install, and a settings test pins the outcome.
- Docs: GLOSSARY ("Reorder"), `docs/spec/send-and-hotkeys.md`, `docs/spec/displays.md`, `docs/decisions/future-candidates.md:101`.
