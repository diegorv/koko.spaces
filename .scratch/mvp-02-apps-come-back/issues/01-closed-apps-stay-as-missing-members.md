# 01: Closed apps stay in the workspace as missing apps

**What to build:** a workspace remembers "the Chrome goes here" after Chrome quits. Each workspace gets a closed-app policy, set from the build-mode panel: show as missing (the default), reopen automatically, or forget. Under show and reopen, a member whose window closes keeps its app, its placement and a fingerprint snapshot, with no window (the one encoding of a missing app). Under forget, it leaves as in MVP 01. The invariant "every member points at a tracked window" becomes "every member with a window points at a tracked window". Reopening comes in 04.

**Blocked by:** none
**Also needs (other feature):** MVP 01's release gate passed (mvp-01-one-display released and in daily use)

**Status:** needs-triage

- [ ] Reducer tests: under show and reopen, a closed window's member stays, with its placement and no window; under forget, it leaves.
- [ ] The build-mode panel model shows the three policies with show as missing selected by default, and choosing one is persisted with the workspace.
- [ ] A runtime-state file written by MVP 01 decodes with every workspace on show as missing, through a tested migration step.
- [ ] The typecheck check and the full suite pass.

## Comments
