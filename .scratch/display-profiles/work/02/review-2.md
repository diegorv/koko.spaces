VERDICT: APPROVED

Re-review, round 2, of the fixes in 946095be (with the Resolution in 299539a2), `git diff 949f4409..HEAD`.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `displayProfilesChanged` reaching a state with no profiles now runs `chooseProfile(among: displays)` (Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:136-147). The launch sends `launched` (which sets the displays) before `profilesEvent` (Sources/KokoPlatform/Engine/Engine+Launch.swift:31-38), so the choice sees the connected displays. `koko profile use` and rule edits arrive with profiles already held, so they only set. A state emptied by `koko profile remove` then `koko profile add` also counts as "first", but a new profile has no rules, so it cannot match: harmless. The Engine now writes `activeProfile` after `displayProfilesChanged` as well (Sources/KokoPlatform/Engine/Engine.swift:477-487). It compares with `settings.activeProfile`, which `profileReply` has already updated before sending the event, so a `profile use` is not written twice. Tests: `ProfileChoiceTests` "a launch with the LG connected makes casa active, though trabalho was saved", "a launch on the built-in panel alone keeps the saved profile", "a launch on the DELL with trabalho saved announces nothing", "koko profile use after the launch does not choose by the displays", and `EngineProfilesTests` "a launch with the DELL connected makes trabalho active and writes it to settings.json" (checks the file on disk and the HUD). All pass. |
| 2 | major | resolved | "plugging in the DELL while trabalho is active announces nothing" and "the portable monitor leaving while the DELL stays announces nothing" (Tests/KokoCoreTests/ProfileChoiceTests.swift:98-110). My mutation replaced the `chosen.name != activeProfile` guard with `true`. ProfileChoiceTests then failed (exit 1): those two tests and the launch-on-the-DELL test failed. I restored the file from a saved copy, and the worktree is clean. |
| 3 | minor | resolved | `joining(_:into:)` (WorkspaceState+Handle.swift:196-206) adds the profile line to the batch's last `.announce` after a newline, and appends one only when the batch has none. Both `observed` return paths use it. Test: "a profile change joins the observation's put-back line in one announcement" expects the single text `…moved back to …\nProfile: trabalho (DELL P2725HE)`, and it passes. The Effect doc comment and docs/spec/displays.md describe the join. |

## Acceptance criteria re-checked

- [met] Test first: a relaunch restores the last active profile from `settings.json`. — The earlier relaunch test still passes, and the new Engine launch test shows that the launch's choice is written to the real `settings.json` (`onDisk().activeProfile == "trabalho"`). EngineProfilesTests: 6 tests, exit 0.
- [met] Test first: a profile change produces one HUD announcement, and no announcement when the profile stays the same. — One announcement: the join test and the launch tests (core and Engine `FakeHUD`). Stays the same: the two new tests and the launch-on-the-DELL test, which the guard mutation turns red. ProfileChoiceTests: 15 tests, exit 0.
- [met] Test first: `koko profile use` sets the profile until the next change, and the next change follows the rules again. — The existing test still passes. The new "koko profile use after the launch does not choose by the displays" shows that the launch choice does not override a later `use`.
- [met] Specs and the skill updated. — docs/spec/displays.md now says a launch chooses, with the LG example and the joined announcement, and the old "a launch itself chooses nothing" is gone. GLOSSARY.md (Profile) and skills/koko/SKILL.md say "at launch and when the displays change".
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 under the runner (bound 540 s). Every targeted test file below exited 0. The ship driver runs the full suite before delivery, so it was not run here.

## Findings

None open or new.

Not findings:
- "First profiles event" means `displayProfiles.isEmpty`, not a dedicated flag. The only other way to reach it is profile remove-all then add. That runs the choice over a profile with no rules, which can match nothing, and the comment at WorkspaceState+Handle.swift:137-142 says so.
- A boot whose displays choose a profile other than the saved one now shows `Profile: …` on the HUD. This follows from the criterion "a profile change produces one HUD announcement".
- Scope: the fix touches only the choice, the join, the Engine's settings write, their tests, and the spec, glossary and skill. No test was weakened or removed. The `state(...)` helper now sends the launch's profiles first, then sets the active profile, which is how the real flow runs.

## Checks run

- `relay check-records`: "no record of this tree". I cited 0 test files from records and ran 9 myself (plus one mutation run).
- Typecheck: `swift build --build-tests && scripts/lint.sh` exit 0 (bound 540 s).
- `scripts/test-file.sh` (bound 300 s each), all exit 0: Tests/KokoCoreTests/ProfileChoiceTests.swift (15), Tests/KokoPlatformTests/EngineProfilesTests.swift (6), Tests/KokoCoreTests/ObservedTests.swift (43), Tests/KokoCoreTests/DisplaySlotTests.swift (6), Tests/KokoCoreTests/ReadModelTests.swift (19), Tests/KokoCoreTests/RandomSequenceTests.swift (4), Tests/KokoPlatformTests/EngineTests.swift (8), Tests/KokoPlatformTests/EngineSettingsTests.swift (17), Tests/KokoPlatformTests/EngineObservingTests.swift (11).
- Mutation: the guard removal described under finding 2 (ProfileChoiceTests exit 1, file restored).
- The runner stopped no command at its bound. I did not run the full suite or the e2e lanes: the full suite is the ship driver's to run.
