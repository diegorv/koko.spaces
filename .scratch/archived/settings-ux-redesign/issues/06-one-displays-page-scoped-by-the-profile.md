# 06: One Displays page scoped by the profile, which takes over the Profiles page

**What to build:** The Displays page, top to bottom:

1. **Profile.** A picker of the profiles that sets the active one as `koko profile use` does. Under it, why it is active: `Chosen by the connected displays: <name> is connected.` when a connected display's name comes from its rules, else `Kept from before: no connected display chooses another profile.` The section's footer reads: `Display names, saved arrangements and preferred displays on this page belong to profile <name>.`
2. **Connected now.** The connected displays drawn to scale where macOS places them (their frames), each with its name (Issue 01) and the workspace it shows. A click selects one, the first in reading order by default. Under the drawing, the selected display:
   - **Built-in:** its name, fixed, with "The Mac's own panel is always Built-in, in every profile."
   - **Named:** a name field that renames it (Issue 03), its model (`AW2724HF`), `Main display` when it is, an info button whose help is the UUID, and Copy UUID.
   - **Unnamed:** Name This Display… (today's slot rule dialog, prefilled), its model, the info button and Copy UUID.
3. **Saved arrangement for <combination>.** One row per display: its name and the workspace it shows there. The footer says `Saved <time>. koko also saves it when it quits.` and offers Apply (at once, as today), Replace with Current and Remove… (each asking first, as today). When nothing is saved: `Nothing saved for these displays yet.` and Save Current Arrangement.
4. **Other saved arrangements (n).** Collapsed. Each row has its combination, its display and workspace pairs, and Remove… (asks first).
5. **Preferred displays.** One row: "When nothing is saved, a display that arrives shows a hidden workspace that prefers it. Each workspace sets its own on the Workspaces page." and Show Workspaces.
6. **Profiles (n).** Collapsed. Each profile with its count of named displays and Remove… (asks first, as today), then Add Profile….

The Profiles page goes. No row shows a UUID or a CLI command.

**Blocked by:** 01, 03, 05

**Status:** resolved

**Notes:**

- Layout reference: the prototype's `DisplaysPage` and `DisplayMap` (`Sources/KokoUXPrototype/DisplaysPage.swift` on `prototype/settings-ux-redesign`). The owner approved it on 2026-11-30.
- Everything the Profiles page does today stays reachable here: choose, add and remove a profile, name a display (add a rule), remove a name (a rule, with its confirmation, from the name field's context menu or a Remove Name… button), save, apply and remove saved arrangements. The rule dialog's "Match by" UUID or name text stays as it is.
- The page follows the state live, as today: a display plugged in, a profile chosen by the displays, or a `koko` command run while the window is open updates it.
- With no active profile: the picker shows `None`, the drawing still shows, the name controls and saved arrangement buttons are disabled, and the footer says to choose a profile.
- The projection (`SettingsWindowModel`) carries each connected display's frame, name, model, kind (built-in, named, unnamed) and shown workspace, tested first. Drop the items only the Profiles page used.
- Update `docs/spec/menu-bar-and-login.md`, `docs/spec/displays.md` (where they name the Profiles page), the glossary's **Settings window** entry and manual check 16 and the other checks that open Profiles.
- No `E2E:` line: nothing moves on the desk by opening the page. Apply is the same event `koko arrangement apply` sends.

- [x] Test first: with `home` active, the AW2724HF named `Alienware` and the built-in panel connected, the page says `home` is chosen by `Alienware`, lists both displays with their frames and shown workspaces, and the saved arrangement `Alienware + Built-in` with `Workspace 2` and `Workspace 5`.
- [x] Test first: an unnamed external display offers Name This Display…, the built-in panel offers no name control, and no item carries a UUID in its text.
- [x] Test first: other saved arrangements list only the ones not connected, and the sidebar has no Profiles page.
- [x] Test first: with no active profile, the name and arrangement controls are disabled with the reason.
- [x] By hand, or with `agent-desktop`: renaming Alienware here changes the slot in `koko state`, and the saved arrangement row follows the new name.
- [x] Docs, the glossary and the manual checks updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-30, branch `issue/06-one-displays-page-scoped-by-the-profile`: docs(settings-ux-redesign): re-check Issue 06 discovery against the worktree; feat: one Displays page scoped by the profile replaces the Profiles page; docs: the Displays page takes over the Profiles page in the specs, glossary and manual checks; docs(settings-ux-redesign): review Issue 06; refactor: drop the orphaned slot rule remove label and cite Displays evidence by symbol; docs(settings-ux-redesign): re-review Issue 06. Deliver: Review round 1 (claude): APPROVED, with one minor finding and one nit. Fixed both in this round, in commit aaed4a5f: 1. minor, fixed: `removeRuleLabel(_:)` in Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift was left unused once the slot rules rows were removed. I deleted it, along with its assertion in the SettingsWindowModelTests test "the slot rules editing texts". Remove Name… already reads out its own visible title, so it does not need a separate label. 2. nit, fixed (docs only): in the Displays page evidence in docs/spec/menu-bar-and-login.md, the stale SettingsWindowModel.swift line ranges are replaced with the symbol names `ConnectedDisplayItem`, `CurrentArrangementItem` and `profileReason`. The Resolution section is recorded in .scratch/settings-ux-redesign/work/06/review.md. Checks: the typecheck (`swift build --build-tests && scripts/lint.sh`) exited 0. `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift` exited 0, with all 70 tests passing. Not checked: other stale line ranges on the same evidence line that the review did not name. I left them as they were. Tests: exit=0 at 0fa9723d (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/settings-ux-redesign/06-deliver.log). Reviews: round 1: APPROVED (.scratch/settings-ux-redesign/work/06/review.md, by claude); round 2: APPROVED (.scratch/settings-ux-redesign/work/06/review-2.md, by claude).
- 2026-11-30, by-hand check with `agent-desktop` on build 0.1.584-46243e8: renaming Alienware to `Mesa06` here changed the slot in `koko rules`, moved the five preferred displays and both saved arrangements (`savedAt` kept), and the section heading read "Saved arrangement for Mesa06 + Built-in"; `koko display-rule rename home Mesa06 Alienware` undid it and the page followed. `settings.json` matched its copy from before the check. Fixed on the way (branch `fix/settings-name-and-a11y`): "Show Workspaces" was named "Preferred displays" for VoiceOver, and the Name field shares the focused-field fix of Issue 05.
