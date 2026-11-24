# 03: ⌃⌥⌘→ and ⌃⌥⌘← reorder workspaces

**Status:** needs-info

**Blocked by:** 02

**What to build:** See `../spec.md`. Owner's idea (2026-11-24): on workspace 2, ⌃⌥⌘→ makes it 3 and the old 3 becomes 2; ⌃⌥⌘← the other way. The bar and the menu label already list workspaces by number, left to right, so the arrow moves the workspace along that order. No window and no display changes.

## Questions for the owner (Claude's recommendation in brackets)

1. App rules (`appRules`) and preferred displays (`preferredDisplays`) are kept by workspace number. Do they follow the workspace, renumbered with it? [Yes: "Chrome goes to 2" keeps meaning Chrome's workspace.]
2. Default names: does a workspace still named "Workspace 2" become "Workspace 3"? [Yes for default names only; a name the owner gave is kept.]
3. A gap (workspaces 1, 2, 4; ⌃⌥⌘→ on 2): take the free 3, or exchange with 4? [Take 3.]
4. At 9 with →, or 1 with ←: nothing and a HUD ("Already last"/"Already first"), no wrap. An unnumbered workspace: nothing and a HUD. [As stated.]
5. Which workspace is reordered: the one shown on the focused display (`targetDisplay`)? [Yes.]

Once answered, this Issue gets its core rule, tests and doc list (GLOSSARY "Workspace move" and a new "Reorder", `docs/spec/send-and-hotkeys.md`, `docs/spec/displays.md`, the smoke `displays` check in `scripts/smoke/displays.py`, which presses ⌃⌥⌘→/⌃⌥⌘← today).
