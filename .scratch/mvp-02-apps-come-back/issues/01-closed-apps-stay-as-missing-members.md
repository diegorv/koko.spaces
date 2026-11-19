# 01: Closed apps stay in the workspace as missing apps

**What to build:** a workspace remembers "the Chrome goes here" after Chrome quits. Each workspace gets a closed-app policy, set from the build-mode panel: show as missing (the default), reopen automatically, or forget. Under show and reopen, the member of a window whose app quits keeps its app, its placement and a fingerprint snapshot, with no window (the one encoding of a missing app). Under forget, it leaves as in MVP 01. A window closed while its app still runs leaves as in MVP 01, under every policy (roadmap decision 5). The invariant "every member points at a tracked window" becomes "every member with a window points at a tracked window". Reopening comes in 04.

- `forgetWindow` (`WorkspaceState+Membership.swift`) has three callers, each with its own outcome:
  - `observe`'s gone windows: a window whose app quit follows the policy; a window closed while its app runs is forgotten as today. Today one `leaving` set holds these together with windows that left for another display; mvp-01-hardening #04 gives the latter a list of their own.
  - a window that left for another display, seen there by `observe` or dropped there (`WorkspaceState+Pointer.swift`): forgotten as today in this Issue; Issue 06 makes it a missing member (E15);
  - relaunch (`WorkspaceState+Relaunch.swift`): keeps forgetting unmatched records until Issue 03.
- A missing member keeps the fingerprint copied from its tracked window before the window is dropped (`joinActiveWorkspace` sets `Member.fingerprint` to nil today), keeps its placements in every configuration, and gets a placement on a display change like any member (the display-change fill skips members with no window today). Invariant 2 (`WorkspaceState+Invariants.swift`) and InvariantTests change for the new wording.
- The bar snapshot (`.scratch/bar-bridge/`, ADR-0009) lists a missing member's app too, owner's choice: each entry of a workspace's `apps` gains `missing`, true when every member of that app in the workspace has no window, false otherwise, present on every entry. The field is added within `protocolVersion` 1; the bar's side (dotfiles `.scratch/sketchybar-v2b/spec.md`) is updated to match, and until then it must ignore the field. Whether the bar's reader ignores an unknown key is not checked.
- Open for triage: whether closing the last window of an app that keeps running counts as a quit (roadmap decision 5 names only "the app quits").
- Open for triage: deleting a workspace moves only its members with a window (`WorkspaceState+Delete.swift`); what happens to its missing members is not decided.

**Blocked by:** none
**Also needs (other feature):** MVP 01's release gate passed (mvp-01-one-display released and in daily use); mvp-01-hardening #01-#03 done (Step 1 for #01, E4 for #02, E22 for #03), and #04 run or moved here (plan Q6, open)

**Status:** needs-triage

- [ ] Reducer tests: under show and reopen, the member of a window whose app quit stays, with its placement and no window; under forget, it leaves; under every policy, a window closed while its app still runs leaves.
- [ ] A reducer test: a missing member, then a switch into a stored display configuration that has no placement for it; invariants 2 and 3 hold.
- [ ] The build-mode panel model shows the three policies with show as missing selected by default, and choosing one is persisted with the workspace.
- [ ] A codec test: a runtime-state file written by MVP 01 decodes with every workspace on show as missing (the field is already persisted with that default; no migration step).
- [ ] A `BarSnapshot` test: a workspace with a missing Chrome lists Chrome with `missing: true`; with one Chrome window open and one missing, `missing: false`; the bar-bridge Contract in `.scratch/bar-bridge/spec.md` shows the field.
- [ ] The typecheck check and the full suite pass.

## Comments
