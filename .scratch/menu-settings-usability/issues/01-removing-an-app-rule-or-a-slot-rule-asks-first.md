# 01: Removing an app rule or a slot rule asks first

**What to build:** The remove button (`minus.circle`) of an app rule on the Apps page, and of a slot rule on the Profiles page, opens a confirmation alert before anything is removed, as the remove buttons of a profile and of a saved arrangement already do. Cancel removes nothing.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: today an app rule's button (`SettingsWindowView.swift`, `appsSection`) and a slot rule's button (`slotRulesSection`) remove at once, while a profile's and a saved arrangement's ask first. One misclick loses a rule with no way back but typing it again.
- Texts, as model constants in `SettingsWindowModel` beside `removeProfileQuestion`:
  - App rule: question `Remove the rule for Google Chrome?`, detail `Its new windows open where they appear. Windows already open stay where they are.`, buttons `Remove` (destructive) and `Cancel`. Check the detail against the glossary's **App rule** (a rule never moves a tracked window).
  - Slot rule: question `Remove the slot rule externo 01?`, detail `A display it matches becomes unclassified until another rule names it. Workspaces that prefer externo 01 keep that preference.`, same buttons. Check the second sentence against the code before keeping it: `WorkspaceDisplayItem.slots` keeps a stored slot whose rule was removed, which suggests the preference stays.
- Use the same alert pattern the view already uses for `removingProfile` (an optional naming what waits for confirmation), not a new mechanism.
- A refusal still shows under the row, as today.
- Update the Apps and Profiles paragraphs of `docs/spec/menu-bar-and-login.md`, which says the slot rule's button "does not ask first".
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the app rule and slot rule questions and details read as above for `Google Chrome` and `externo 01`.
- [ ] Both remove buttons open their alert; Remove removes the rule as today, Cancel leaves `settings.json` unchanged.
- [ ] By hand, or with `agent-desktop`: on the Apps page, ⊖ on a rule opens the alert, Cancel keeps the row; on the Profiles page the same for a slot rule. A rule removed by hand is added back afterwards.
- [ ] `docs/spec/menu-bar-and-login.md` updated.
- [ ] The typecheck check and the full suite pass.

## Comments
