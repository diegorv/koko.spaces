# 02 discovery: keep the active profile during startup

**Re-checked at `be51b1d8` (build step).** Every file:line below still holds: the writeback is `Engine.swift:491–499` (`if mayChooseProfile` at 496), `profilesEvent` at `Engine+Settings.swift:185`, `writeSettings` at 260, launch's `observeNow` and `send(profilesEvent)` at `Engine+Launch.swift:29,38`, the held-observation fake at `FakeWindowSystem.swift:66–80`. No earlier Issue of this audit has landed on these lines. One change to the plan: the regression builds its Engine like the suite's `launchedEngine` (no `variantRecoveryFiles`), since the other tests in the suite omit them and the writer only awaits mirror preparation when those files are set; the bug path does not depend on them. The `isLaunched` guard also covers a pre-launch `.displayProfilesChanged` (a Settings-window edit before Accessibility is granted), which the unlaunched reducer drops the same way.

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, starting on the built-in panel with a saved active profile of `casa` can clear the selection before the desk exists. The owner then loses access to that profile’s slot rules and saved arrangements until selecting it again. Its definitions and arrangements still exist. The code admits this event order. Its occurrence on the owner’s Mac has not been measured.

The profile contract keeps the last active profile when zero or several profiles match the external displays. A single match can replace the saved selection at launch or on a later display change (`GLOSSARY.md:125`, `.scratch/archived/display-profiles/issues/02-automatic-profile-choice.md:13`).

1. Trusted startup starts services and submits an asynchronous launch task. Launch awaits mirror preparation and its first observation (`Sources/KokoPlatform/Engine/Engine+Trust.swift:21`, `Engine+Launch.swift:23`).
2. An app or display notification can request a separate scan, finish first, and queue `.observed` before the launch task sends its event batch (`Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:46`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:73`).
3. The reducer discards that event while unlaunched (`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:26`). The Engine nevertheless copies `state.activeProfile`, initially nil, over `settings.activeProfile` (`Sources/KokoPlatform/Engine/Engine.swift:496`).
4. The settings writer captures that nil at entry. A successful field write removes the durable selection. Launch also builds its first profiles event from these mutable settings, so the panel-only desk starts without a selected profile (`Sources/KokoPlatform/Engine/Engine+Settings.swift:185,260`, `Engine+Launch.swift:38`).

## Files that change

- `Tests/KokoPlatformTests/EngineProfilesTests.swift` gains an Engine regression that seeds a temporary settings file and controls both observations through the existing `FakeWindowSystem`. Construct the Engine in this case. The suite’s `launchedEngine` helper at line 29 drains the launch queue before returning.
- `Sources/KokoPlatform/Engine/Engine.swift` changes the profile writeback condition in `process(_:scanAskedAt:foreground:)` at line 496. Require `state.isLaunched` alongside the existing event-type and value checks. Apply the guard to both the in-memory assignment and its settings write.

## Plan (test first, one commit each)

1. **Expose the overwrite using the Engine queue.** Seed the suite’s temporary `LiveSettingsFile` with the DELL profile `trabalho`, LG profile `casa`, and active profile `casa`. Give the trusted Engine the decoded settings, an empty fake runtime state file, `[macBook]` with `isBuiltIn = true`, the temporary variant recovery files, and a settings writer that records the field/value pairs then delegates to the disk file. Seed before starting the recorder.
   - Enable `holdsObservations` before `engine.start()`. Wait for launch observation 0. Call `engine.requestScan()` and wait for two held observations. Release only observation 1, await the scan task, then use a queued `engine.read` as a FIFO barrier. Require that the core is still unlaunched and that the scan reached the queue. Register cleanup to release held continuations, finish the Engine and remove the test directory. Use bounded waits, following the held-scan cases in `EngineObservingTests.swift`.
   - Drain the settings writer while the launch observation is still held. This particular suspension occurs after mirror preparation finishes. Expect the Engine settings and decoded file to retain `casa`, and the recorder to contain zero nil writes of `.activeProfile`.
   - Release observation 0, disable further holds, await launch submission, drain the event queue, then drain the writer again. Require `state.isLaunched`, `casa` in core, Engine settings and decoded settings, and the original two definitions on disk. The current code should fail on the selection assertions. Future targeted check: `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift`.
2. **Write a profile back only after the core has launched.** Add the single launch-state check to the profile synchronization block. The test above should pass. Exercise the existing positive controls at `EngineProfilesTests.swift:142,167`, where a uniquely matching DELL chooses and persists `trabalho` on hotplug and at startup. These cases catch a fix that accidentally suppresses valid automatic choices.

## Defaults taken

- The settings file owns the initial choice. An unlaunched core has not chosen a profile. The first accepted `.displayProfilesChanged` after launch can still select and persist a different profile.
- Gate this one synchronization. Profile initialization, scan scheduling, authentication state, user edits made before Accessibility is granted, and variant recovery have their own existing paths.
- The held-observation fixture reaches the bug without adding a suspension hook to the runtime reader. Both the runtime read and the launch observation precede enqueueing the launch batch. Only the latter already has deterministic controls.
- Issue 02 can ship independently of the inventory and runtime-recovery issues (03 and 04). If another change edits the launch sequence, retain the pre-launch queue-order assertion when rebasing the test.

## Risks / not done

- The periodic window-ID check needs a baseline. The triggering independent scan must come from a real notification or an equivalent explicit request. The scenario does not require a poll tick.
- A uniquely matching monitor may mask the lost selection later in the launch. Checking the write recorder before releasing observation 0 detects the unwanted write even in that case.
- The implemented `build-01` scenario covers fresh startup and the seeded desk. It does not hold an observation or start with the manual profile used in this regression. The Engine test supplies the ordering check. Any live sign-off belongs to a future owner run.
- Discovery used static inspection only. The exact wall-clock frequency and the effects of filesystem write failures on real hardware remain unmeasured.

See the [call chain](evidence.md), the [independent validation plan](validation.md) and the [implementation issue](../../issues/02-startup-active-profile.md).
