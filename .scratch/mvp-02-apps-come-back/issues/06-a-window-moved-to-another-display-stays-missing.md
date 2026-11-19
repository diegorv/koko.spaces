# 06: A window moved to another display stays as a missing member

**What to build:** until MVP 03 Issue 01 lets windows on every display be members, a window that leaves the main display, seen there by `observe` or dropped there, becomes a missing member of its workspace instead of being forgotten (E15). It keeps its app, its placements and a fingerprint snapshot, with no window, like the missing members of Issue 01. While its app runs, it is kept out of the missing-apps HUD and out of reopen launches (roadmap decision 6a); once its app quits, it is a missing member like any other. This rule has an Issue of its own (roadmap decision 6b).

- Today both routes call `forgetWindow`: `observe`'s `leaving` set, for a window whose centre is on another display (`WorkspaceState+Observed.swift`), and the drop with the cursor on another display (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`). mvp-01-hardening #04, once run, gives `observe` a list of its own for windows left for another display; the drop site has none.
- Relaunch keeps forgetting unmatched records until Issue 03.
- The rule is transitional: MVP 03 Issue 01 removes or narrows it.
- Open for triage: whether this applies under every closed-app policy or only under show and reopen (E15 says nothing about the policy).
- Open for triage: "Blocked by 04" comes only from the second checkbox, which needs Issue 04's HUD and launch effects; Issue 04 waits for the E17 and plan Q4 answers. Whether the first part (a member instead of a forget) is split off so it does not wait is decided at triage; no owner answer sets this dependency.
- The tests that pin today's forget on another display change to this outcome: ObservedTests `a window now centred on another display, with the display configuration unchanged, leaves its workspace` and DropTests `a drop with the cursor on another display takes the window out of its workspace`.

**Blocked by:** 01, 04

**Status:** needs-triage

- [ ] Reducer tests: a window observed centred on another display, and a window dropped with the cursor on another display, leave a member of its workspace with its placements and no window.
- [ ] Reducer tests: entering a workspace with such a member while its app runs gives it no HUD entry under show and no launch effect under reopen; after its app quits, it is offered or launched like any missing member.
- [ ] The typecheck check and the full suite pass.

## Comments
