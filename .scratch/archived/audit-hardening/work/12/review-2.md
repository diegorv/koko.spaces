VERDICT: APPROVED

Independently re-reviewed the changes since `060435ac` through `0b68d102`.

## Previous findings

| Prior finding | Disposition | Evidence |
| --- | --- | --- |
| 1. Known pre-replacement failure suppressed newer runtime state | Resolved | The live writer reports errors during input reading, directory preparation and encoding before attempting the atomic replacement. Those errors retain the last confirmed mirror. The real-directory failure probe now persists and recovers both the final name C and its disconnected arrangement. Possibly completed replacements still require inspecting disk. |
| 2. Ordinary save skipped the latest durable generation | Resolved | Settings publication compares the accepted, durable and confirmed projections. My original probe now repairs C on an ordinary preference save once C is durable. The additional offline Design control verifies that publishing an older durable Code cannot overwrite Design during that save or quit. |

## Acceptance criteria

- [met] Begin with a failing regression that successfully persists a variant rename while failing its mirror write, then relaunches from both files and inspects the subsequently persisted arrangements. — Regression 4155f645 exercises the original loss via a failed mirror, relaunch and a subsequent persisted arrangement. The same test passed on the corrected tree.
- [met] Preserve variants, placements, seats, accordion marks and distinct connected/disconnected display configurations across failed rename, add and delete mirroring. Use representative regressions for distinct reconciliation paths rather than a Cartesian test matrix across every field and display. — The rename, add and delete controls retain the expected variants, zone/accordion, seats and disconnected placements after relaunch. The independent repeated-failure case now reads C from runtime before relaunch and again after restart.
- [met] Cover renumber exchanges and transitions between numbered and unnumbered workspaces; stale definitions never migrate to the wrong workspace. — The swap and unnumbered acquisition cases check both stable workspaces, the disconnected arrangement, the archived conflicting offline edit and the correct names under the new numbers.
- [met] Retain pending work after failure and recover at the retry opportunities approved in Issue 09 without requiring another variant edit. Older queued writes cannot supersede newer definitions. — An ordinary settings save publishes C once a later runtime write made it durable, and preserves Dev while C is still solely in memory. The timer, later-save and bounded final retry controls passed. The intermediate B write, including an atomic replacement followed by an uncertain result, is settled before C.
- [met] Preserve unrelated settings fields and the documented outcomes of genuine offline edits, including the approved conservative bootstrap/conflict behavior. Do not introduce a historical migration framework. — The temporary-file tests inspect the archived bytes, skip all writes after a bootstrap archive failure, retain unrelated fields and respect independent offline edits. In the new offline Design control, an unrelated save and orderly quit preserve Design even though the first launch-time runtime write failed.
- [met] Inject interruption between persistence steps and repeated write failure. Verify recovery through real codecs and temporary files, not only recorded save callbacks. — The temporary-file tests check actual decoded state and settings after repeated failure and restart. Both independently authored round-one probes passed in the same disposable copy after applying the corrected writer sources.
- [met] Keep normal first-variant relaunch behavior and write-before-window-effects ordering. Orderly quit follows the bounded policy from Issue 09. — First-variant selection, runtime write ordering, dispatch and termination deadline controls passed. A prior failure known to precede atomic replacement no longer suppresses persistence of a subsequent accepted rename.

## Findings

No open or new findings.

## Verification

I independently ran 380 Swift tests in 12 suites at this tree. The selection covered Gather, seat and command resolution, pointer/dispatch, Engine requests/settings/runtime/variants, relaunch, mirror recovery and live settings files. All passed. No Swift files were cited from relay records. Configured Swift build with tests, repository lint, TypeScript and diff checks passed.

I repeated the two independently authored round-one probes in the disposable checkout with the corrected production writer. Both passed, together with its nine existing mirror tests. The frozen branch tests also passed the genuinely uncertain intermediate write and the offline Design case introduced at 602b3b7f.

Owner live E2E sign-off is pending for the scenarios listed in the issue.

## Resolution

The first delivery suite at `3483a674` found eight assertions failing in four Engine template tests. Their expected settings omitted the mirror receipt written at launch or on a layout change. Logging also showed an older receipt on a queued template save with the latest definitions. At `3819f62c` the template tests obtain the independently expected generation from runtime bytes before the template action and retain full settings equality checks. The remaining overwrite assertion and two real-file assertions failed. Recreating settings during a queued preference save lost the confirmed generation and made a subsequent intentional offline rename back to the old name disappear on relaunch.

Fix `3323cec3` keeps each confirmed projection with its own receipt. An uncertain result reads back both values. A whole-file fallback uses the confirmed pair even if another intent has already been accepted. All 605 tests in 24 affected Swift suites passed, including all 18 Engine template tests and four deterministic orderings of the real-file fallback. The Swift build with tests, lint, TypeScript and diff checks passed.
