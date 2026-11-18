# 03: Visual workspace switcher

**What to build:** a switcher shows the workspaces as thumbnails with their names and numbers. The user moves through it with arrows or digits and confirms with Return, as fast as the hotkeys. By default the thumbnails are drawn from each workspace's zone layout with app icons in their zones, which avoids asking for the Screen Recording permission. Window snapshots, which need that permission, are a triage decision.

**Blocked by:** none
**Also needs (other feature):** MVP 01's release gate passed (mvp-01-one-display released and in daily use)

**Status:** needs-triage

- [ ] Switcher model tests: one entry per workspace in number order, each with its zones and the app of each zone's members.
- [ ] Tests: arrows move the selection and wrap, a digit selects that workspace, Return sends a switch to it, and Esc sends nothing.
- [ ] The typecheck check and the full suite pass.

## Comments
