VERDICT: APPROVED

Reviewed `git diff main...HEAD` (d51eb266, 82e1e157, 6af5bfef) against the Issue's criteria, the spec, and the discovery plan.

## Acceptance criteria

- [met] The Engine test holds launch observation 0, completes trigger scan 1, and proves through the FIFO that the observed event was handled before launch. — `EngineProfilesTests.swift:199-232` sets `holdsObservations` before `engine.start()`. It waits until `heldCount == 1` (the launch observation), calls `requestScan()`, waits until `heldCount == 2`, releases only index 1 and awaits `engine.scanning`. The FIFO `engine.read { state.isLaunched } == false` and `handled == ["observed"]` (from `didHandle`) show that `.observed` was handled before `.launched`.
- [met] During that interval, the Engine and decoded file keep the selected profile and there is no recorded `.activeProfile = nil` settings write. — Lines 234-237 drain `settingsWriting` while observation 0 is still held. They then check `engine.settings.activeProfile == "casa"`, `onDisk().activeProfile == "casa"`, and that the `writes` recorder in the `saveSettings` closure has no `.activeProfile` write of nil. Mutation check: with `state.isLaunched,` removed from `Engine.swift:498`, all three expectations failed (lines 235, 236, 237), along with the three post-launch ones (245-247). With the fix restored, the file passes.
- [met] After launch and queued writes finish, the core, Engine settings and disk all select `casa`. Both profile definitions survive. — Lines 239-249 release observation 0 and await `launching`, a FIFO read and `settingsWriting`. They then check `handled == ["observed", "launched"]`, `engine.state.activeProfile`, `engine.settings.activeProfile` and `onDisk().activeProfile` all equal to `"casa"`, and `onDisk().profiles == [trabalho, casa]`.
- [met] Existing tests for a uniquely matching DELL profile on launch and hotplug continue to persist the new selection. — The hotplug test (`EngineProfilesTests.swift:142`) and the DELL-at-launch test (`:167`) are unchanged in the diff and pass at this tree (relay record below). The guard only adds `state.isLaunched`. Both tests choose `trabalho` after the core has launched: the launch's `profilesEvent` is sent after `.launched` (`Engine+Launch.swift:38`), and the hotplug `.observed` comes later still. So the guard does not block either write.
- [not met] The implemented fresh-start scenario provides future owner sign-off for surrounding launch behavior. The deterministic Engine test covers the event interleaving. — The second sentence is met by the regression above. The first is owner-only: the owner's `build-01` E2E run and sign-off on a real Mac are still to come, and no agent can do them. This does not hold back APPROVED.

## Checks run in this review

- Typecheck: `swift build --build-tests && scripts/lint.sh` under `relay timeout 540` returned exit 0.
- Test files cited from relay records at this HEAD (5), each "passed at this tree, relay record":
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift` (the added test's file)
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineQuitSavesArrangementTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineRequestTests.swift`
- Test files I ran myself (4), all exit 0. They cover the pre-launch paths, which are the only behavior the guard changes:
  - `EngineObservingTests.swift`: 11/11. It has the held-scan and pre-launch observation cases.
  - `EngineTrustTests.swift`: 6/6. It covers the untrusted-to-trusted launch.
  - `EngineSettingsTests.swift`: 18/18. It covers settings writes.
  - `EngineRandomSequenceTests.swift`: 3/3. Its support file touches `activeProfile`.
- Mutation run (1): `EngineProfilesTests.swift` against `Engine.swift` without the `isLaunched` guard returned exit 1, with 6 failed expectations, all in the new test. I then restored the source from a saved copy and the worktree is clean.
- The test verdict rests on these 9 test files plus the mutation run. No command was stopped at its bound (no exit 124).
- Not run here: the full suite and E2E (quick, build-01). The ship driver runs the full suite, and the owner runs E2E.

## Correctness notes

- `isLaunched` is `!workspaces.isEmpty` (`WorkspaceState.swift:169`). The reducer drops every event other than `.launched` and `.setAccordionPadding` while unlaunched (`WorkspaceState+Handle.swift:26`). So before launch `state.activeProfile` is always the initial nil, and the guard stops only the nil copy. After launch the guard is always true and changes nothing.
- The guard also fixes the same overwrite for a `.displayProfilesChanged` sent before launch (a Settings-window edit before Accessibility is granted). In that case the settings already hold the new choice, and the launch's `profilesEvent` passes it on. The discovery notes record this.
- Scope: one condition and its comment in `Engine.swift`, plus one test. The discovery change is the workflow's own record. The test builds its Engine without `variantRecoveryFiles`, unlike the discovery plan. That gap is documented, and the writer path the bug uses does not depend on those files.

## Findings

None.
