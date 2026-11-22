# 05: An accordion zone

**What to build:** Windows dropped on the same zone each fill the whole zone and overlap exactly; only the front one shows, and ⌃⌥⌘C brings the next forward (`docs/spec/zones-drag-and-snap.md`). The owner's AeroSpace stacks windows as an accordion (`accordion-padding = 30`): the windows behind are offset, so their edges show and the stack is visible. The owner (2026-11-22) wants a zone that can be marked accordion: the windows in it are offset by a padding, and the focused one comes to the front.

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Sources/KokoSpaces/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** none

**Status:** needs-triage

**Notes:**

- Owner's answers (2026-11-22): per zone, marked in build mode; the offset comes from a setting, 30 pt by default like their accordion-padding.
- Open for the criteria: horizontal or vertical offset (AeroSpace has h_accordion and v_accordion; the owner's VS Code and GitHub Desktop stack is v_accordion in aeroespace-space's workspace-2 preset); how the offset is laid out (each window inset by padding from the zone's edges, the front one full minus the padding on the side the others show, as AeroSpace does); what ⌃⌥⌘C and focus changes do to the order; how a saved template keeps the accordion mark; how the variants of Issue 01 keep it.
- Multiple displays: the padding applies in whichever display shows the workspace.

- [ ] The remaining questions are settled with the owner (recorded in Comments), then the Issue is set to ready-for-agent with test-first criteria.

## Comments

- 2026-11-22, owner's answers to the remaining questions (survey):
  1. The direction is chosen per zone when it is marked accordion: horizontal (edges left and right) or vertical (edges top and bottom), AeroSpace's h_accordion and v_accordion.
  2. Focus (click, ⌘Tab, ⌃⌥⌘C) brings that window to the front: it takes the zone less the others' edges, and the order of the edges stays fixed; only which window is in front changes.
  3. The accordion mark and its direction are part of the zone: saved with "Save as template…" and kept in each variant (Issue 01).
  Every question is answered: next step, test-first criteria and ready-for-agent.
