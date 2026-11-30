# 05: The Profiles page lists the connected combination's saved arrangement once

**What to build:** On the Profiles page's "Saved arrangements" section, the connected combination appears in one row only: the top row, with its status and its Save Current Arrangement, Apply and Remove buttons, which also shows the slot lines and the save time when it is saved. The list under it holds only the other combinations the active profile saved.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Why: on 2026-11-29 the page showed `Alienware · Saved` with its three buttons, and right under it `Alienware · Connected` with the slot lines, the save time and a second remove button (`minus.circle`). Two rows and two remove buttons for one saved arrangement.
- The top row's subtitle is the slot lines and `Saved <date and time>` of the connected combination, as `SavedArrangementItem` writes them today (`shown` and `savedLine`), taken from the same code, not a copy. Not saved: no subtitle, as today.
- `SavedArrangementItem.isConnected` and `connectedArrangementTitle` ("Connected") are then unused; remove them, and their tests, if nothing else reads them.
- The Remove button of the top row keeps its confirmation alert. The list's rows keep theirs.
- Issue 09 reuses the slot lines on the Displays page; keep the function those lines come from shared.
- Update the "Saved arrangements" part of `docs/spec/menu-bar-and-login.md` and manual check 16 in `docs/manual-checks.md`.
- No `E2E:` line: nothing moves on the desk.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `home` active, `Alienware` connected and saved, and `Alienware,built-in` also saved, the current arrangement carries `Alienware: Workspace 2` and its save time, and the list holds only `Alienware,built-in`.
- [x] Test first: with the connected combination not saved, the current arrangement has no slot lines and the list holds every saved combination.
- [ ] By hand, or with `agent-desktop`: the page shows one row for the connected combination and one remove control for it.
- [x] `docs/spec/menu-bar-and-login.md` and manual check 16 updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-29, branch `issue/05-the-connected-arrangement-is-listed-once`: docs(menu-settings-usability): Issue 05 discovery; feat: list the connected combination's saved arrangement only in the top row; docs: the connected saved arrangement is shown once on the Profiles page; docs(menu-settings-usability): Issue 05 review; docs(menu-settings-usability): Issue 05 review resolution. Deliver: Review round 1 (claude): APPROVED, with 1 minor finding. Rejected for this step: finding 1, minor (owner-only), docs/manual-checks.md:537, the hand check that the running Profiles page shows one row and one remove control for the connected combination. It needs the owner's desk, real windows that move, and the lid closed and opened again (manual check 16, steps 1, 2, 6, 7, 9), so an agent step cannot run it. The owner runs manual check 16 and records the result. Model tests cover the single row and the lid-closed path. The reason is recorded under "## Resolution" in .scratch/menu-settings-usability/work/05/review.md. No code changed, so no targeted checks were re-run. Checks: relay after-review returned [] (exit 0). Tests: exit=0 at f3b993cd (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/menu-settings-usability/05-deliver.log). Reviews: round 1: APPROVED (.scratch/menu-settings-usability/work/05/review.md, by claude).
