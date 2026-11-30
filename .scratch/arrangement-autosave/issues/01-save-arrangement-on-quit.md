# 01: Quitting koko saves the connected combination's arrangement

**What to build:** When koko quits (Quit from the menu, or macOS quitting it at logout or restart), it saves the desk as the active profile's arrangement for the connected combination, as `koko arrangement save` would, but only when that combination already has a saved arrangement. The owner no longer loses the changes made since the last save by quitting.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Builds on display-profiles Issue 03 (saved arrangements, done; `.scratch/archived/display-profiles/`).
- The owner's decisions (2026-11-28, `.scratch/arrangement-autosave/spec.md`): the save replaces an existing saved arrangement only; a combination never saved by hand stays unsaved, so quitting with an unusual combination connected creates nothing. Both termination paths save: Quit from the menu and the logout or restart quit (`applicationShouldTerminate`, `Engine.terminate`), which also covers `scripts/install.sh`'s relaunch, since it quits koko. A crash saves nothing.
- This amends the display-profiles decision that a saved arrangement "is written only when the owner runs `koko arrangement save`", and its Out of scope line "Automatic memory of the last state of a combination". Update both in `.scratch/archived/display-profiles/spec.md`, and the specs that repeat them (`docs/spec/displays.md`, "only another save replaces it"; `docs/spec/persistence-and-recovery.md`, the quit behaviours).
- The save runs in the `quit` rule (`WorkspaceState.quit()` in `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`) before the restores, so it records the shown workspaces and placements as koko keeps them, not the restored frames, and the clean-shutdown write of `state.json` carries it. It reuses `saveArrangement()` (`WorkspaceState+SavedArrangements.swift`), so it stores exactly what the CLI's save stores.
- It saves nothing, silently, when no profile is active, when the combination has no saved arrangement in the active profile, before the first launch (`quit()` already returns early then), or when the desk has no window (the save's own refusal). No HUD line on quit; one log line on the termination logger says which combination was saved.
- `koko arrangement save` and the Settings window and menu saves stay as they are.

- [x] Test first, in `Tests/KokoCoreTests/SavedArrangementTests.swift`: with `pessoal` active and `built-in,externo 01` saved, a workspace switched on the AW2724HF and a window moved to another zone, then `quit`, the saved arrangement for `built-in,externo 01` equals what `saveArrangement()` stores at that moment.
- [x] Test first: `quit` with a combination the active profile has not saved creates no arrangement; with no active profile it changes no arrangement.
- [x] Test first, in `Tests/KokoPlatformTests`: Quit from the menu and the logout termination each write the updated saved arrangement to the real `state.json` with the clean-shutdown flag.
- [ ] By hand, a new check in `docs/manual-checks.md`: save with the lid open, switch the AW2724HF to another workspace, quit and relaunch koko, close the lid and open it: the AW2724HF shows the workspace it showed at the quit.
- [x] `.scratch/archived/display-profiles/spec.md` and `docs/spec/` updated as the Notes say.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened as display-profiles Issue 05 from the owner's feedback after setting up the `home` profile: changes made after the last save are lost when koko quits.
- 2026-11-28: moved to its own feature, `arrangement-autosave`, as Issue 01, so display-profiles could be archived.

- 2026-11-30, branch `issue/01-save-arrangement-on-quit`: docs(arrangement-autosave): discovery for Issue 01; feat: quitting koko replaces the connected combination's saved arrangement; docs: a quit replaces the connected combination's saved arrangement; style: wrap the quit log-level expectation to the line limit; docs(arrangement-autosave): review for Issue 01; docs: a quit cut short by a hung app keeps the saved arrangement. Deliver: shipped without a re-review: docs/spec/persistence-and-recovery.md. Review round 1: APPROVED (.scratch/arrangement-autosave/work/01/review.md, by claude), with two nits. Fixed nit 1 (docs/spec/persistence-and-recovery.md:51): the logout section now says that a quit cut short by a hung app leaves the saved arrangement as it was. The quit's save only reaches disk through the clean-shutdown write; I confirmed this in Engine.swift, where the .quit branch persists after waitForEffects. - not fixed (nit): Tests/KokoPlatformTests/EngineQuitSavesArrangementTests.swift:79-81 — The test is named "Quit from the menu …" but calls `engine.quit()` directly. The real menu Quit goes through `NSApplication.terminate` and `engine.terminate`, which the logout test already exercises. The doc comment above the test says this. Fix (optional): name the test after `Engine.quit()`, or note that the two real paths share `terminate`. These nits are not tracked further. Checks: only the doc changed and no test mentions it, so I ran no tests. relay after-review exited 0 and listed only that doc, as docs. Tests: exit=0 at 6c95b0d5 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/arrangement-autosave/01-deliver.log). Reviews: round 1: APPROVED (.scratch/arrangement-autosave/work/01/review.md, by claude).
