# 09: The Displays page says when a saved arrangement decides instead of the preferred displays

**What to build:** The Displays page's preferred-display section opens with a line that follows the connected combination. It says whether the active profile has a saved arrangement for that combination and, when it does, what that arrangement puts on each display. The section's note says in plain words when the preferred displays count. The owner sees on the Displays page itself that the 1-to-9 pickers do not decide what each display shows when a saved arrangement covers the combination.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: after `.scratch/arrangement-details-ui/` Issues 01 and 02 the owner read "Alienware: Workspace 2" on the Profiles page next to five workspaces that all prefer `Alienware` on the Displays page, and could not tell which one wins. The current note (`SettingsWindowModel.workspaceDisplaysNote`) says it, but in one long sentence that is easy to miss.
- The line, at the top of the section, above the 1-to-9 rows, drawn from the same state as the Profiles page's "Saved arrangements" (`CommandReply.ArrangementsListing`, the workspaces):
  - With a saved arrangement for the connected combination: `<combination> has a saved arrangement. It decides what each display shows:`, then one line per slot exactly as arrangement-details-ui Issue 01's rows write them (`Alienware: Workspace 2`, `built-in: 5 · Music`, `<slot>: deleted workspace`), reusing that code, not a copy.
  - Without one: `<combination> has no saved arrangement, so a monitor that arrives shows the hidden workspace that prefers its slot.`
  - With no active profile: no line. The section's footer already says why the pickers are disabled.
  - It follows a lid change, a plug or a `koko arrangement save`/`remove` while the window is open, as the Profiles page does.
- The note, replacing `workspaceDisplaysNote`, must stay true to `docs/spec/displays.md#a-hidden-workspace-may-prefer-a-display`: the preference is also read when a switch rule's window opens for a hidden workspace, when a workspace move fills the display it left, and on a replug fill, even while a saved arrangement covers the combination. So it must not say the pickers "don't apply". Proposed text: "When the displays change, a saved arrangement for the new combination decides what each display shows. Without one, a monitor that arrives shows the hidden workspace that prefers its slot. A rule that switches to a hidden workspace, and a workspace move, also use these choices. koko prefer <workspace> <slot> sets them." The build may shorten it but keeps those facts.
- The 1-to-9 pickers, the "Connected displays" rows and the single-display hint stay as they are. Nothing on this page changes a saved arrangement or a preference that the pickers did not already change.
- This amends the spec decision "The Displays page stays as it is" (`.scratch/arrangement-details-ui/spec.md`). Update it, and the Displays page in `docs/spec/menu-bar-and-login.md` (the Settings window's section).
- No `E2E:` line: nothing moves on the desk. The line on screen is a hand check.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `home` active and `Alienware,built-in` connected and saved with workspace 2 on `Alienware` and workspace 5 on `built-in`, the Displays section's line names the combination as saved and lists `Alienware: Workspace 2` then `built-in: Workspace 5`.
- [ ] Test first: with `Alienware` connected and not saved, the line says it has no saved arrangement; with no active profile there is no line.
- [ ] Test first: the slot lines come from the same function as the Profiles page's saved arrangement rows (a workspace renamed since shows its new title, one deleted since reads `deleted workspace`).
- [ ] The note is replaced, and its text is checked against `docs/spec/displays.md` (the four readers of the preference).
- [ ] By hand: manual check 15 in `docs/manual-checks.md` gains a step: with a saved arrangement for the connected combination the Displays page lists its slots, and after closing the lid into a combination with none it says so.
- [ ] `.scratch/arrangement-details-ui/spec.md` and `docs/spec/menu-bar-and-login.md` updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-29: opened from the owner's feedback while testing Issue 02: the Profiles page's "Alienware: Workspace 2" next to workspaces 1 to 5 all preferring `Alienware` was confusing. Owner's choice: a line on the Displays page that follows the connected combination, plus a plain note, over a text-only change or adding each display's live workspace.
- 2026-11-29: moved from `arrangement-details-ui` (its Issue 03) to `menu-settings-usability` as Issue 09, with the other Settings window fixes. Issue 07 changes the rows under this line and waits for it.
