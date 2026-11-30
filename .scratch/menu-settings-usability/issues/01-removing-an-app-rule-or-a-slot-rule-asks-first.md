# 01: Removing an app rule or a slot rule asks first

**What to build:** The remove button (`minus.circle`) of an app rule on the Apps page, and of a slot rule on the Profiles page, opens a confirmation alert before anything is removed, as the remove buttons of a profile and of a saved arrangement already do. Cancel removes nothing.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Why: today an app rule's button (`SettingsWindowView.swift`, `appsSection`) and a slot rule's button (`slotRulesSection`) remove at once, while a profile's and a saved arrangement's ask first. One misclick loses a rule with no way back but typing it again.
- Texts, as model constants in `SettingsWindowModel` beside `removeProfileQuestion`:
  - App rule: question `Remove the rule for Google Chrome?`, detail `Its new windows open where they appear. Windows already open stay where they are.`, buttons `Remove` (destructive) and `Cancel`. Check the detail against the glossary's **App rule** (a rule never moves a tracked window).
  - Slot rule: question `Remove the slot rule externo 01?`, detail `A display it matches becomes unclassified until another rule names it. Workspaces that prefer externo 01 keep that preference.`, same buttons. Check the second sentence against the code before keeping it: `WorkspaceDisplayItem.slots` keeps a stored slot whose rule was removed, which suggests the preference stays.
- Use the same alert pattern the view already uses for `removingProfile` (an optional naming what waits for confirmation), not a new mechanism.
- A refusal still shows under the row, as today.
- Update the Apps and Profiles paragraphs of `docs/spec/menu-bar-and-login.md`, which says the slot rule's button "does not ask first".
- No `E2E:` line: nothing moves on the desk.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the app rule and slot rule questions and details read as above for `Google Chrome` and `externo 01`.
- [x] Both remove buttons open their alert; Remove removes the rule as today, Cancel leaves `settings.json` unchanged.
- [ ] By hand, or with `agent-desktop`: on the Apps page, ⊖ on a rule opens the alert, Cancel keeps the row; on the Profiles page the same for a slot rule. A rule removed by hand is added back afterwards.
- [x] `docs/spec/menu-bar-and-login.md` updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-29, branch `issue/01-removing-an-app-rule-or-a-slot-rule-asks-first`: docs(menu-settings-usability): Issue 01 discovery; feat(settings): confirmation texts for removing an app rule or a slot rule; feat(settings): ask before removing an app rule or a slot rule; docs(spec): removing an app rule or a slot rule asks first; docs(menu-settings-usability): Issue 01 review; docs(manual-checks): Apps page remove alert step in check 18. Deliver: shipped without a re-review: docs/manual-checks.md. Review round 1: APPROVED (.scratch/menu-settings-usability/work/01/review.md, by claude). Fixed finding 2 (nit, docs): manual check 18 has a new step 5 for the Apps page. Click remove on the Spotify row, read the alert, press Cancel, then click remove again and press Remove. The expected line gives "Remove the rule for Spotify?" and its detail. The restore step is now step 6, and Setup, Points here and Record are updated to match. Rejected finding 1 (minor): only the owner can do the by-hand run. It needs this branch's build to replace the koko on the live desk and it edits the real settings.json. The owner's steps are now written down in manual check 14 step 6 (slot rule) and manual check 18 step 5 (Apps page). The by-hand criterion is still open until the owner runs them and records the result in this Issue's Comments. - not fixed (nit): `Sources/KokoSpaces/SettingsWindowView.swift:220` and `:534`: the edited doc comment lines run past the wrap width of the lines around them ("…a button that removes it after asking, a note while", "…button that asks first (`koko display-rule remove`), and \"Add Rule…\", which opens the"). Fix: rewrap the two comments. These nits are not tracked further. Checks: no code changed, so no test file or typecheck was run. A grep of Tests and e2e found no test that reads docs/manual-checks.md. relay after-review exit 0, and every changed file is docs. Not verified: nobody has opened the two alerts by hand yet. Tests: exit=0 at 0df0789e (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/menu-settings-usability/01-deliver.log). Reviews: round 1: APPROVED (.scratch/menu-settings-usability/work/01/review.md, by claude).
