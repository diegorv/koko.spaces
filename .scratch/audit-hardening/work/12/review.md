VERDICT: CHANGES_REQUESTED

Independently reviewed the integrated product changes at `5688d3d4`.

## Acceptance criteria

- [met] Begin with a failing regression that successfully persists a variant rename while failing its mirror write, then relaunches from both files and inspects the subsequently persisted arrangements. — Regression 4155f645 precedes the implementation. It writes the rename into a temporary runtime file, interrupts the live settings write, relaunches and checks the saved arrangement and mirror again.
- [not met] Preserve variants, placements, seats, accordion marks and distinct connected/disconnected display configurations across failed rename, add and delete mirroring. Use representative regressions for distinct reconciliation paths rather than a Cartesian test matrix across every field and display. — Single failures for rename, add and delete preserve layouts, placements, seats and marks in the integration fixtures. During repeated real pre-write failures, a second accepted rename never reaches writable runtime and is lost on relaunch (finding 1).
- [met] Cover renumber exchanges and transitions between numbered and unnumbered workspaces; stale definitions never migrate to the wrong workspace. — Numbered swaps and the tenth workspace acquiring a number preserve the original stable owner, offline arrangement and recovery copy in the real-file tests.
- [not met] Retain pending work after failure and recover at the retry opportunities approved in Issue 09 without requiring another variant edit. Older queued writes cannot supersede newer definitions. — A later ordinary save can skip an already durable pending generation (finding 2). Repeated definite mirror failure also obstructs persistence of a newer intent (finding 1). The intermediate-write gating tests cover successful, failed and uncertain results for B while C waits.
- [met] Preserve unrelated settings fields and the documented outcomes of genuine offline edits, including the approved conservative bootstrap/conflict behavior. Do not introduce a historical migration framework. — Independent edits and ambiguous number ownership are resolved against durable evidence with verified archive copies of both originals. A forced archive failure with a queued early Settings edit keeps both original files intact through quit.
- [met] Inject interruption between persistence steps and repeated write failure. Verify recovery through real codecs and temporary files, not only recorded save callbacks. — VariantMirrorRecoveryTests drives the Engine and real temporary files, including a successful atomic write followed by an uncertain result. Two additional independent probes exposed the outstanding retry gaps.
- [not met] Keep normal first-variant relaunch behavior and write-before-window-effects ordering. Orderly quit follows the bounded policy from Issue 09. — First-variant selection is retained and the held-final-write test reaches the termination deadline. A known pre-replacement settings failure can nevertheless hold back a subsequent runtime write without failing the event itself (finding 1).

## Findings

1. **Major** — `Sources/KokoPlatform/Engine/Engine+Settings.swift:203`. Every settings error is recorded as uncertain, including a failed read of the original that occurs before the writer attempts replacement. `Engine+RuntimeState.swift:83` subsequently suppresses runtime persistence while settings remain unreadable. With temporary settings replaced by a directory, the Engine accepted B and C. Only B reached writable state.json. After returning the original settings bytes and relaunching, C was gone. Distinguish definite pre-replacement failures from genuinely uncertain outcomes, keep the last confirmed base and allow newer intents to reach runtime. Retain the guard for a write that could already have landed.
2. **Major** — `Sources/KokoPlatform/Engine/Engine+Settings.swift:175`. A rename that initially cannot write runtime also cannot issue its mirror. A subsequent ordinary workspace edit made C durable, then the next settings save wrote the requested border width but left the old Dev variant on disk. The retry flag only tracks a failed attempted mirror. Recognize the current durable projection differing from the confirmed one as pending at the approved retry opportunities, including ordinary settings saves. Preserve the rule that settings can publish only a durable intent.

## Verification

Independent verification at `5688d3d4` passed 583 Swift tests in 23 suites. The targeted filter covered Gather, seat, command resolution, Engine requests/settings, pointer/dispatch, mirror recovery, real codecs, live stores, core geometry, transfer, and both random sequence suites. Swift build with tests, repository lint, E2E TypeScript and diff checks passed. No Swift test files were cited from relay records. I ran the affected suites independently. Runtime tests used local fixtures and temporary files.

In a disposable copy of the reviewed source, I added two temporary-file Engine probes to VariantMirrorRecoveryTests. Both failed with three total assertions. The other nine tests in the suite passed. The new probes independently confirmed the two findings.

Owner E2E sign-off remains open for the scenarios listed in the issue.

## Resolution

1. Regression commit `ec99be86` reproduced the two lost-C assertions with readable runtime storage and repeated actual settings preparation failures. Fix `6d6c37a1` distinguishes errors before atomic replacement from an operation that might have landed. A definite failure retains the last confirmed base and permits the newer intent to reach runtime. Unknown outcomes still require inspection.
2. The same regression commit reproduced C missing on disk after the next ordinary preference save, even though a later workspace edit had made it durable. The writer now compares the accepted current projection with the durable projection on every eligible save. The additional control at `602b3b7f` exposed a stale explicit quit retry when an offline edit had been adopted and its first runtime write still failed. Fix `f6ce932a` applies the same publication rule to that retry. The test checks the preference save, the retained offline edit and the close of that session.

After both fixes all 586 targeted Swift tests in 23 suites passed, including real temporary-file mirror regressions and both random sequence suites. The configured Swift build with tests, lint, E2E TypeScript and diff checks passed.
