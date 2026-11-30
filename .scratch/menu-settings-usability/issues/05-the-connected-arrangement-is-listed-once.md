# 05: The Profiles page lists the connected combination's saved arrangement once

**What to build:** On the Profiles page's "Saved arrangements" section, the connected combination appears in one row only: the top row, with its status and its Save Current Arrangement, Apply and Remove buttons, which also shows the slot lines and the save time when it is saved. The list under it holds only the other combinations the active profile saved.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: on 2026-11-29 the page showed `Alienware · Saved` with its three buttons, and right under it `Alienware · Connected` with the slot lines, the save time and a second remove button (`minus.circle`). Two rows and two remove buttons for one saved arrangement.
- The top row's subtitle is the slot lines and `Saved <date and time>` of the connected combination, as `SavedArrangementItem` writes them today (`shown` and `savedLine`), taken from the same code, not a copy. Not saved: no subtitle, as today.
- `SavedArrangementItem.isConnected` and `connectedArrangementTitle` ("Connected") are then unused; remove them, and their tests, if nothing else reads them.
- The Remove button of the top row keeps its confirmation alert. The list's rows keep theirs.
- `.scratch/arrangement-details-ui/` Issue 03 reuses the slot lines on the Displays page; keep the function those lines come from shared.
- Update the "Saved arrangements" part of `docs/spec/menu-bar-and-login.md` and manual check 16 in `docs/manual-checks.md`.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `home` active, `Alienware` connected and saved, and `Alienware,built-in` also saved, the current arrangement carries `Alienware: Workspace 2` and its save time, and the list holds only `Alienware,built-in`.
- [ ] Test first: with the connected combination not saved, the current arrangement has no slot lines and the list holds every saved combination.
- [ ] By hand, or with `agent-desktop`: the page shows one row for the connected combination and one remove control for it.
- [ ] `docs/spec/menu-bar-and-login.md` and manual check 16 updated.
- [ ] The typecheck check and the full suite pass.

## Comments
