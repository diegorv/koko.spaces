# 06: A hotkey puts the focused window in a zone

**What to build:** A window gets a zone only by a drag of its title bar onto the zone (or by a template change). On 2026-11-22 the owner's-day scenario could not grab a maximized Chrome window or KokoBrain at any of six title-bar points, and the owner's AeroSpace habits are keyboard-driven. A hotkey puts the focused window into zone N of the workspace shown on its display, as a drop on that zone would (same placement, restore and focus border), with no preset.

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Sources/KokoSpaces/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** none

**Status:** needs-triage

**Notes:**

- Owner's answers (2026-11-22): its own Issue, done first among the daily-workflow gaps (small and independent of presets).
- Open for the criteria: the key family (for example ⌃⌥⌘ with F1 to F4, or ⌃⌥⌘⇧ with a letter row), the zone order it counts in (the template's numbered order shown in build mode), what it does in a workspace with no zones, whether it is recordable in Settings like the other hotkeys (MVP 02 Issue 14), and how it relates to an accordion zone (Issue 05).
- Multiple displays: the zone is resolved in the display that shows the window's workspace.

- [ ] The remaining questions are settled with the owner (recorded in Comments), then the Issue is set to ready-for-agent with test-first criteria.

## Comments

- 2026-11-22, owner's answers to the remaining questions (survey):
  1. Keys: ⌃⌥⌘ with F1 to F9, zone N in the template's numbered order (as build mode shows it).
  2. A workspace with no zones, or no zone N: the HUD says "No zone N" (as "No workspace 9") and nothing moves.
  3. Recordable in Settings as a family row, "Put window in zone", that changes the modifiers of all nine, like the switch and send rows.
  4. A zone that already holds windows: the window joins it, stacked, as a drop would; in an accordion zone (Issue 05) it joins the accordion, in front.
  Every question is answered: next step, test-first criteria and ready-for-agent.
