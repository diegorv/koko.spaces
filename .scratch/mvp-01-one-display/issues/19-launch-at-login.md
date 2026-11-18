# 19: Launch at login

**What to build:** the menu gets a "Launch at login" checkbox, off by default. Ticking it asks macOS to start koko at login and unticking it removes that, and the checkbox always shows what macOS actually settled on, including "waiting for approval in System Settings".

**Blocked by:** 03

**Status:** ready-for-agent

**Notes:**

- **Login item** (SW-15): `SMAppService.mainApp` behind a small protocol with a live implementation and a fake. koko never registers on its own.
- **Status menu model**: the checkbox reflects the status macOS reports: enabled (ticked), not registered (unticked), or requires approval (unticked, with a row that opens the Login Items pane).

**User stories:** 88.
**Glossary:** status menu model.
**Rules:** SW-15, SW-16, SW-22, SW-40.

- [ ] Status menu model tests: the checkbox mirrors each status of a fake login-item service (enabled, not registered, requires approval), and only "requires approval" shows the approval row.
- [ ] Tests with the fake service: ticking calls register once and unticking calls unregister once; a fresh launch calls neither.
- [ ] The typecheck check and the full suite pass.

## Comments
