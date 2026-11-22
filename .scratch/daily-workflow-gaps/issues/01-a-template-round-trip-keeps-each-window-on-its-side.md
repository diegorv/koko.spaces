# 01: A template change and back keeps each window on its side

**What to build:** Choosing a template moves each zoned window to the new zone that overlaps its old zone the most, the first on a tie (`docs/spec/build-mode-and-templates.md`, "Choosing a template"). Going Halves → Full → Halves therefore puts every window in the left half: on 2026-11-22, KokoBrain was on the left and Claude on the right of workspace 3; after Full and back to Halves both were on the left. The owner switches a workspace between "two apps side by side" and "one zone with the apps stacked" and expects the side-by-side view to come back as it was. Going back to a layout the workspace had before restores each window to the zone it had in that layout.

**Files:** Sources/KokoCore/, Tests/KokoCoreTests/, docs/spec/

**Blocked by:** none

**Status:** needs-triage

**Notes:**

- Likely shape: each workspace remembers, per template (built-in or the owner's, by name) and display configuration, the zone each member had the last time that template was applied. Applying a template the workspace has a memory for restores those zones; a window with no memory (new since) falls back to today's overlap rule. aeroespace-space calls these variants: several named presets per workspace and one default.
- Open questions for the owner:
  1. Is the memory per template name, or a small set of named variants per workspace ("code", "stack") that a hotkey or the panel switches between?
  2. Should a divider moved inside a layout be remembered with it?
  3. Should switching variants be one hotkey (cycle) or the build panel only?
- Multiple displays: the memory is per display configuration, like the zone layout (MVP 03 Issue 12).

- [ ] The owner answers the open questions (recorded in Comments), then the Issue is set to ready-for-agent with test-first criteria.

## Comments

- 2026-11-22, owner's answers (survey):
  1. Named variants per workspace (two or three layouts with a name, such as "side by side" and "stacked"), each remembering where each app was; the aeroespace-space variants model.
  2. The divider sizes are remembered per variant.
  3. One hotkey cycles the focused workspace's variants without build mode (like AeroSpace's alt-shift-a); the key is to be proposed in the criteria.
  Issue 04 builds on the variants: a variant also names which apps go in which zone.

- 2026-11-22, owner's answers to the remaining questions (survey):
  4. Hotkey: ⌃⌥⌘L cycles the focused workspace's variants.
  5. Variants are made both ways: in build mode ("New variant…" copies the current layout and asks a name; Rename… and Delete in its context menu, like templates) and by hand in settings.json.
  6. Up to 9 variants per workspace; every workspace starts with one (today's layout); the first in the list is the default, the one a relaunch and a new workspace start on.
  7. A variant always keeps the current state (zones, the apps in them, the divider): no Save button.
  Every question is answered: next step, test-first criteria and ready-for-agent.
