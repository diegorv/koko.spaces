# 03: A zone layout per display in build mode

**What to build:** in build mode the zones of every display are drawn, and the floating panel offers a zone layout picker per display. Choosing a template for one display changes only that display in this workspace (UX-4, UX-8, UX-11).

**Blocked by:** 01

**Status:** needs-triage

- [ ] A reducer test: `chooseTemplate` on the second display changes only that display's zone layout and remaps only that display's zone-placed members.
- [ ] Build-mode panel model tests: one picker per connected display, each marking its current template.
- [ ] The typecheck check and the full suite pass.

## Comments
