# 01: Connected displays on the Displays page

**What to build:** The Displays page lists every connected display, so the owner can see how koko names each one without `koko state`.

**Blocked by:** none

**Status:** resolved

**Notes:**

- A "Connected displays" section, first on the Displays page, one row per display in reading order (the order of `koko state`'s `displays`): the display's name, its slot in the active profile (`built-in`, a rule's slot such as `externo 01`, or `unclassified`), and whether it is the main display.
- The UUID is shown on each external display's row with a button that copies it, since `koko display-rule add-uuid` takes it. The built-in panel has no copy button: its slot never comes from a rule.
- With no active profile, external displays show `unclassified` and the section footer says `koko profile use <name>` chooses one (reuse `noActiveProfileTitle` wording where it fits).
- The rows come from the Engine's state, so plugging in or unplugging a monitor, or closing the lid, updates the list while the window is open.
- Read-only here. Issue 03 adds the button that names a display.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: on fixture B with `pessoal` active and a rule naming the AW2724HF `externo 01`, the model gives two rows in reading order, the AW2724HF as `externo 01` and main, the MacBook panel as `built-in`.
- [x] Test first: with no active profile, the external display's slot is `unclassified` and the footer names `koko profile use`.
- [x] Test first: an unclassified display's row carries its UUID; the built-in panel's carries none.
- [x] The section updates when the displays change while the window is open (by hand, in `docs/manual-checks.md`).
- [x] `docs/spec/` (the Settings window's section) updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).

- 2026-11-28, branch `issue/01-connected-displays`: docs(settings-profiles-ui): Issue 01 discovery; feat: connected displays on the Settings window's Displays page; docs: connected displays in the Settings window spec and manual check 12; test: shorten the connected displays test names to the line limit; docs(settings-profiles-ui): Issue 01 review; docs: Displays note placement and connected displays evidence in the Settings spec. Deliver: shipped without a re-review: docs/spec/menu-bar-and-login.md. Review rounds: round 1 by claude, APPROVED with three nits. Deliver fixed the two doc nits and left the third. Fixed: - Nit 2 (docs/spec/menu-bar-and-login.md:102): the spec now says Hotkeys and Apps show their note as the header of their one section. Displays shows its note as the header of the workspace rows' section, below "Connected displays". - Nit 3 (docs/spec/menu-bar-and-login.md:104): the evidence line now also cites SettingsWindowModel.swift:109-130 and :287-295, and SettingsWindowView.swift:278-312. I checked each range against the source. - not fixed (nit): `.scratch/settings-profiles-ui/issues/01-connected-displays.md:17`: the criterion says "fixture A", but its rows (AW2724HF main and first) are arrangement B's. The test covers both arrangements, so the code needs no change. Fix: the owner may correct the criterion to "fixture B" (or "fixtures A and B") when closing the Issue. These nits are not tracked further. Checks: only documentation changed, so no tests needed to run. A grep of Tests/, e2e/ and scripts/ found no test that asserts the edited spec text. `relay after-review` exited 0 and listed only docs/spec/menu-bar-and-login.md, as docs. Tests: exit=0 at de12f14f (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/settings-profiles-ui/01-deliver.log). Reviews: round 1: APPROVED (.scratch/settings-profiles-ui/work/01/review.md, by claude).
- 2026-11-28, manual check 12 on koko 0.1.1043-df4bf65, arrangement B (AW2724HF main), driven through the Accessibility tree with agent-desktop and the koko CLI; the owner unplugged the AW2724HF and closed the lid. Passed. Rows in `koko state` order: "AW2724HF · Main", its UUID, `externo 01` and a copy button; "Built-in Retina Display", `built-in`, no UUID and no button. Copy then `pbpaste` gave 48BEBDA8-2A72-4FE5-97FA-03C2C311F0BC. With the window open: unplugged, only the MacBook row, now "· Main"; replugged, both; lid closed, only the AW2724HF row; lid open, both. With no active profile the AW2724HF read `unclassified` and the footer "No active profile: koko profile use <name> chooses one"; after `use pessoal` both went back.
