VERDICT: APPROVED

## Acceptance criteria

- [met] Core: the bring-in returns `.announce("<app> brought into <workspace name>")` (core test); no announce outside build mode. — `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:148-151` returns the restore and then `.announce("\(member.app.rawValue) brought into \(workspaces[target].name)")`, where `target` is the build display's workspace. `ActivatedTests` (lines 193-210 on one display, 220-255 on fixture A while building on the AW2724HF) expect it. The one-display row names the target, "Workspace 2", and not Mail's source workspace, so a source/target mix-up would fail it. Outside build mode, branch 4 (`activate`, line 58) still returns only `switchTo`'s effects. `ActivatedTests."activating a parked window whose app has no shown window here switches to its workspace, then focuses that window"` compares the whole effect list, so an announce there would fail it. `SeatsTests:580-588` covers the seated bring-in and `MembersOnEveryDisplayTests:299` the every-display bring-in. All of them pass in my run.
- [met] Build panel: one line "⌘Tab or a Dock click on a window from another workspace brings it here." — `BuildModePanelModel.bringInLine` (`Sources/KokoCore/BuildMode/BuildModePanelModel.swift:25`) has exactly this text, and `BuildModePanelModelTests:33-37` pins it. `Sources/KokoSpaces/BuildModePanelView.swift:50` draws it as a caption under the seats line. No test draws the panel, and nobody has checked it by hand. The spec says so.
- [met] Docs: `docs/spec/build-mode-and-templates.md` (Bringing a window from another workspace). — Lines 154-164 now give the HUD line with an example, the panel line, "announces nothing" outside build mode, a multi-display status (core-tested on fixture A, not hand-checked on two monitors) and evidence. Every test name the evidence cites exists. See findings 1 and 2 for two gaps in the multi-display text.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. The targeted tests pass: all of KokoCoreTests (1264 tests in 85 suites, exit 0) and KokoPlatformTests' EngineHotkeyTests, EngineVariantsTests and EventLogLineTests (54 tests in 3 suites, exit 0). The branch does not touch `e2e/`.

## Checks run (by this review)

- Typecheck and lint: `swift build --build-tests && scripts/lint.sh` under the 540 s bound, exit 0.
- `swift test --skip-build --filter '^KokoCoreTests\.'` under the 300 s bound, exit 0: 1264 tests in 85 suites. This includes every test file the diff changes: ActivatedTests, SeatsTests, BuildModePanelModelTests, MembersOnEveryDisplayTests and RandomSequenceTests. It also includes the suites of the code the diff changes (FocusedDisplayTests, GatherTests and the others that activate while building).
- `swift test --skip-build --filter '^KokoPlatformTests\.(EngineHotkeyTests|EngineVariantsTests|EventLogLineTests)/'` under the 300 s bound, exit 0: 54 tests in 3 suites. These are the engine suites that send `activated` while building.
- The runner stopped no command at its bound (no exit 124).
- My test verdict rests on these test files: ActivatedTests, SeatsTests, BuildModePanelModelTests, MembersOnEveryDisplayTests, RandomSequenceTests, the rest of KokoCoreTests, EngineHotkeyTests, EngineVariantsTests and EventLogLineTests.
- Scope: the diff touches only the core rule, the panel model and view, the tests that compare bring-in effects, and the spec section, plus the workflow's discovery record. There is no scope creep.

## Findings

1. minor — `docs/spec/build-mode-and-templates.md:162`: the line "the window can come from a workspace hidden or shown on the other display" is wrong under its natural reading. The rule brings in only a parked window of a hidden workspace (`WorkspaceState+Activated.swift:52`, `isHidden`). A window of the workspace the other display shows is shown, so it takes branch 1: it is focused and nothing moves. The phrase comes from the Issue's text, but the spec should state the rule. Fix: "the window can come from any hidden workspace, whichever display it was last shown on (its frame is mapped into the build display)".
2. minor — `docs/spec/build-mode-and-templates.md:225`: the section now has the `multi-display` tag, and `docs/spec/README.md:31` says that tag points to each file's "Multiple displays" section. That section has no bring-in bullet. Fix: add a short "Bring-in" bullet there: core-tested on fixture A (`ActivatedTests."while building on the AW2724HF, ⌘Tab to a window last shown on the MacBook brings it into the AW2724HF's workspace inside its visible frame"`), not hand-checked on two monitors, arrangement B and the lid closed not tested.

## Resolution

- Finding 1 fixed: docs/spec/build-mode-and-templates.md now says the window comes from any hidden workspace, whichever display it was last shown on (frame mapped into the build display), and that a window of the workspace the other display shows is focused there and nothing moves.
- Finding 2 fixed: the "Multiple displays" section already had a "Window brought in with ⌘Tab" bullet, so it was extended rather than duplicated: only a hidden workspace's window is brought in; core-tested on fixture A (the `ActivatedTests` AW2724HF row); not hand-checked on two monitors; arrangement B and the lid closed not tested.
