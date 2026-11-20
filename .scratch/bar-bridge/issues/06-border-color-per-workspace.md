# 06: The focus border takes the active workspace's colour

**What to build:** the owner runs JankyBorders (`borders`) for the focus border. A small listener outside koko gives the border a colour per workspace, so the active workspace shows at a glance. On each `dev.diegorv.koko-spaces.deskChanged` notification (Issue 03), it reads `snapshot.json` (Issue 02), takes the active workspace and runs `borders active_color=<colour>` for it. koko itself does not change: this is another consumer of the bar bridge, like the bar.

**Files:** to decide at triage (see Notes)

**Blocked by:** 03

**Status:** wontfix

**Notes:**

- Idea from 2026-11-19, while fixing zone-resize Issue 05: the border is drawn better by JankyBorders, which follows a moving window smoothly, than koko could draw it. koko only tells it what to show. The owner asked for it as an Issue, not to be built now.
- `snapshot.json`'s `active` is the workspace **id**, not its number. Match it against `workspaces[].id` and take the `number` or `name` from there.
- Check before building, from JankyBorders' README or source: that running `borders` with new arguments updates the instance already running (from memory, not checked), and the colour format (`0xAARRGGBB`).
- To decide at triage:
  - where the listener lives (this repo's `scripts/`, or the owner's dotfiles), and in what: a distributed notification needs a small Swift (or similar) helper, since a shell script cannot observe one; a bar that already subscribes to `deskChanged` could run the command instead;
  - the colour of each workspace: fixed by number, or set by the owner per workspace;
  - what to do at start, before the first notification (read `snapshot.json` once), and when koko is not running (leave the border as it is).
- Later, not part of this Issue: a different colour for a window placed in a zone than for a free one. That needs per-window placement in the snapshot, which is a koko change.

- [ ] Switching workspace changes the border colour within a moment, with koko unchanged.
- [ ] The listener starts with the border already in the active workspace's colour.

## Comments

- 2026-11-19: superseded by `.scratch/focus-border/` (Issue 01). The owner uninstalled JankyBorders; koko draws the border itself, for zoned windows only, in one colour the owner sets. Status left to the owner.
- 2026-11-19, wontfix (owner's decision): JankyBorders is uninstalled; koko draws the border itself (focus-border Issue 01).
