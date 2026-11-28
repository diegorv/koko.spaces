# 03: Saved arrangements per profile and monitor combination

**What to build:** The owner saves the current desk for the active profile and the current monitor combination: which workspace each slot shows, and the layout of each workspace (zones and window placements). When the same combination comes back in the same profile, koko applies exactly what was saved. A combination with no saved arrangement keeps what is on screen and says so on the HUD.

**Blocked by:** 01

**Status:** resolved

**Notes:**

- Key: (profile, sorted slots of the connected monitors, with the lid state). The lid state is the built-in panel being connected or not. An unclassified monitor is keyed by its UUID, as in Issue 01.
- The arrangement stores, per slot: the workspace shown. Per workspace: the zones and placements for that combination (the existing per-combination arrangement, now keyed by slot instead of UUID).
- Nothing is copied from another combination. Nothing is remembered without `save`. A saved arrangement is replaced only by another `save`.
- Applying: a switch of each monitor to its saved workspace, then the saved layout. This goes through the same switch and layout code as today; no new placement rules.
- A workspace in a saved arrangement that no longer exists (deleted since) is skipped on apply and reported on the HUD.
- CLI: `koko arrangement save` (for the active profile and combination), `koko arrangement apply [<combination>]`, `koko arrangement list`, `koko arrangement remove`. `koko state` shows whether the current combination has a saved arrangement.
- A combination with no saved arrangement: nothing moves; the HUD says "combinação nova, sem arranjo salvo". The new-monitor rule (workspace for a monitor that just arrived) is in Issue 04.

- [x] Test first, in `Tests/KokoCoreTests`: saving with the built-in panel and the Dell stores each slot's workspace and each workspace's layout under that key.
- [x] Test first: after the Dell is unplugged and replugged, the same combination applies the saved workspaces and layouts exactly, and nothing from another combination leaks in.
- [x] Test first: a combination with no saved arrangement moves no window, and the HUD announcement is shown once.
- [x] Test first: the same combination in another profile has its own saved arrangement, and saving in one does not change the other.
- [x] Test first: a saved workspace that was deleted is skipped on apply and reported.
- [x] Test first, in `Tests/KokoPlatformTests`: `koko arrangement save|apply|list|remove` round-trip through the CLI; `save` on an empty desk is refused as a usage error.
- [x] Specs, the glossary (arrangement, combination) and the skill updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the display-profiles spec (`.scratch/display-profiles/spec.md`).

- 2026-11-28, branch `issue/03-saved-arrangements`: docs(display-profiles): discovery for saved arrangements; feat(displays): save and apply the desk per profile and monitor combination; test(displays): profile choice tests read the profile line alone; feat(cli): koko arrangement save, apply, list and remove, and koko state's arrangement; test(cli): koko arrangement help, parser, wire lines and koko state at schema 9; test(e2e): koko state at schema 9, with the arrangement in the copied fixtures; docs: saved arrangements in the displays, CLI, koko state and persistence specs, glossary and skill; style: swift format the arrangement changes; docs(display-profiles): review of saved arrangements; fix: a saved arrangement keeps each workspace's active variant and applies into it; test: saved arrangement refusals and the saved arrangements in the runtime state codec; docs(display-profiles): resolution of the Issue 03 review; docs(display-profiles): re-review of saved arrangements; fix: find a saved arrangement's variant by name, not index; docs(display-profiles): second re-review of saved arrangements. Deliver: Review rounds: round 1 CHANGES_REQUESTED (.scratch/display-profiles/work/03/review.md), then a fix round ran; round 2 APPROVED (.scratch/display-profiles/work/03/review-2.md) with one minor finding, fixed here. Fixed (round 2, finding 1, minor): the restore code matched the saved variant by index and name together. After an earlier variant was deleted, a variant that still existed was skipped, and the HUD said it "no longer exists". restore(_:) in Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift now looks the variant up by its unique variantName. The SavedWorkspace doc comment now says that too. New test in Tests/KokoCoreTests/SavedArrangementTests.swift: "a saved variant whose index shifted after an earlier variant was deleted is found by name on replug". It saves with variant 1 "Stacked" active, deletes variant 0 and replugs. It failed before the fix and passes after it. No nits were open. Checks: typecheck (swift build --build-tests && scripts/lint.sh) exit 0; SavedArrangementTests.swift 10/10 passed; EngineArrangementTests.swift 3/3 passed. Not checked: the full suite and a manual run in the real app. Tests: exit=0 at f3e6bd10 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/display-profiles/03-deliver.log). Reviews: round 1: CHANGES_REQUESTED (.scratch/display-profiles/work/03/review.md, by claude); round 2: APPROVED (.scratch/display-profiles/work/03/review-2.md, by claude); round 3: APPROVED (.scratch/display-profiles/work/03/review-3.md, by claude).
