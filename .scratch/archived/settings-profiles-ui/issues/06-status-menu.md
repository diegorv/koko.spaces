# 06: The active profile and "Save arrangement" in the status menu

**What to build:** The koko status menu shows the active profile and offers "Save arrangement", so the most common action after arranging the desk needs neither the Settings window nor the CLI.

**Blocked by:** 05

**Status:** resolved

**Notes:**

- A disabled line in the status menu names the active profile and the connected combination, such as `Profile: pessoal (built-in,externo 01)`, or `No active profile`.
- "Save arrangement" runs the same Engine method as Issue 05's Save button. When the combination already has a saved arrangement it is titled "Replace saved arrangement" instead of asking for confirmation, since a menu has no room for a dialog. With no active profile it is disabled.
- The outcome (saved, or the refusal's text) is announced on the HUD, as other menu actions are.
- "Profiles…" opens the Settings window on the Profiles page, as the unavailable hotkeys row opens Hotkeys (`SettingsNavigation`).
- The status menu has its own model (a sibling of `SettingsWindowModel`); its tests go there.

- [x] Test first, in the status menu model's tests: with `pessoal` active on `built-in,externo 01` and nothing saved, the menu shows the profile line and "Save arrangement"; with one saved, "Replace saved arrangement"; with no active profile, `No active profile` and the item disabled.
- [x] Test first, in `Tests/KokoPlatformTests`: the menu item's action saves the arrangement as Issue 05's button does and announces it on the HUD.
- [x] The menu and "Profiles…" are hand-checked (`docs/manual-checks.md`).
- [x] `docs/spec/` (the status menu's section) updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).

- 2026-11-28, branch `issue/06-status-menu`: docs(settings-profiles-ui): Issue 06 discovery; feat: Engine.saveArrangementFromMenu announces the save on the HUD; feat: the active profile, Save Arrangement and Profiles… in the status menu; docs: the active profile and Save Arrangement in the status menu, and manual check 17; style: format the status menu profile items and their tests; docs(settings-profiles-ui): Issue 06 review; docs: the profile items in the untrusted menu and their evidence. Deliver: shipped without a re-review: docs/spec/menu-bar-and-login.md, docs/spec/permissions-and-setup.md. Review round 1 by claude: APPROVED, with two doc nits and one owner-only note. Both nits are fixed in commit c567ba92. Finding 1 (nit) is fixed: docs/spec/permissions-and-setup.md:79 now says Rename…, Save Arrangement, Profiles…, Settings… and Quit stay enabled while koko is untrusted. It also says that when the Engine refuses a Save it announces the refusal on the HUD. Its Evidence range changed from StatusMenu.swift:43-73 to :43-84. Finding 2 (nit) is fixed: the Evidence at docs/spec/menu-bar-and-login.md:80 now cites the new code: StatusMenuModel.swift:66-76, :119-122 and :258-264, StatusMenu.swift:65-74 and Engine+Menu.swift:15-22. The ranges this branch shifted are updated: StatusMenuModel.swift :93-105, :207-209 and :232-242, and StatusMenu.swift:44-84. Finding 3 (owner-only, does not block): manual check 17 for criterion 3 cannot be done here. It needs the owner's Mac and the AW2724HF with the lid closed, so docs/manual-checks.md still says 'Last done: never'. The resolution of each finding is in .scratch/settings-profiles-ui/work/06/review.md under '## Resolution'. Checks: none were re-run after the fix because it changed only markdown, which no targeted check reads. At the reviewed HEAD the typecheck exited 0 and the six test files the review names passed. relay after-review exited 0 and listed only docs files. Not verified: other Evidence line references in docs/spec were already stale on main and were left as they are. Tests: exit=0 at c567ba92 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/settings-profiles-ui/06-deliver.log). Reviews: round 1: APPROVED (.scratch/settings-profiles-ui/work/06/review.md, by claude).
- 2026-11-28, manual check 17 on koko 0.1.1043-df4bf65, arrangement B (AW2724HF main), driven through the Accessibility tree with agent-desktop and the koko CLI; the owner unplugged the AW2724HF and closed the lid. Passed. With `check17`, after Show All Windows and a separator: greyed "Profile: check17 (built-in,externo 01)", enabled Save Arrangement, Profiles…. Save Arrangement showed the HUD "Saved the arrangement of built-in,externo 01 in profile check17" (screenshot), listed it for check17, moved no window, and the item then read "Replace Saved Arrangement"; Replace asked nothing, showed the same HUD and moved no window. With the lid closed (read during check 16, profile `check16`, nothing saved for `externo 01`) the line read "Profile: check16 (externo 01)" and the item "Save Arrangement". Profiles… opened the window on Profiles after it was closed on General. `koko profile remove check17` gave "No active profile" and a greyed Save Arrangement, and deleted check17's arrangement; after `use pessoal` the line read "Profile: pessoal (built-in,externo 01)".
