VERDICT: APPROVED

Independently re-reviewed `c02580da...66f2106b` against both round-one findings and all current Issue 04 criteria.

## Previous findings

| Finding | Disposition | Evidence |
|---|---|---|
| 1. Physical backup payload contradicted a declaration of absence | Resolved | restore-payloads.ts checks the directory and the absent leaf before displacing current files. The new tests exercise a regular file, a directory, a dangling link and a files root that cannot be inspected as a directory. |
| 2. A live file could reappear during installation despite a declaration of absence | Resolved | restore.ts rechecks each absent live leaf after the final awaited Koko check and immediately before importing defaults. My reproduction preserved the unexpected live bytes and recorded zero imports and launches. |

## Acceptance criteria

- [met] Reject missing or mismatching backup payloads, including defaults, before displacing current files or importing/deleting defaults; preserve current bytes on prevalidation failure. — Each declared positive payload is verified before displacement. The new backup absence check requires an inspectable files directory and ENOENT on the named entry. I reproduced the contradictory settings payload with the production CLI and observed unchanged current settings.
- [met] Verify prepared file copies before installation and retain displaced originals through subsequent failures. Report copy, install and import failures distinctly. — Preparation and the existing staged checks remain intact. The final check now also verifies absence before defaults import. Failure leaves the unexpected live entry and displaced originals available, with separate phase diagnostics.
- [met] Do not launch Koko or run dependent window re-homing after an essential file/defaults restoration failure. Independent safe recovery steps may continue and must be reported separately. — Both earlier review cases now produce an unsuccessful essential step and zero defaults imports or Koko launches. The new CLI regression includes an actual re-home step and checks it is skipped. The planner continues independent steps.
- [met] Keep failed file/defaults recovery pending and return an unsuccessful restore-CLI result with actionable diagnostics and preserved evidence. — Both independent reproductions returned exit 1 and kept pending. The CLI tests check the affected path, preservation of displaced evidence and the skipped actions.
- [met] Preserve the successful recovery path, including domains/files genuinely absent at backup and existing byte-preservation guarantees. — The positive CLI control restored an actually absent snapshot as absent, imported defaults once, launched Koko once, retired pending and returned 0. The exact-tree backup/restore tests cover byte preservation and Issue 01's fail-closed defaults policy.
- [met] Use production planner/executor paths with temporary files and fake processes; assert command ordering and unchanged bytes, not just a failure flag. — The added CLI tests create temporary FakeMac homes, inject the file at the last process check, inspect live and displaced bytes and assert the fake command log. I independently repeated the two original review cases and a success control.
- [met] Update the restore contract and tests that previously expected relaunch after failed file restoration. Do not weaken unrelated recovery criteria. — The contract reviewed in round one still matches the recovery ordering. No existing criterion or test assertion was weakened by the fix.

## Findings

No open or new findings.

## Verification

- All eight affected test files passed at this tree, relay record from `e2e/`: `bun test src/restore-cli.test.ts src/safety/restore.test.ts src/safety/session.test.ts src/safety/backup.test.ts src/run.test.ts src/safety/harness-01.test.ts src/safety/rehome.test.ts src/abort-admission.test.ts`. Cited 8 files and reran 0 covered files. The red log from before the fix recorded five false-success failures and eleven passing controls. The green output records 157 passes and 1,263 assertions.
- Independently exercised three production CLI outcomes through temporary FakeMac homes. The two contradictory cases both returned 1, kept pending and prevented imports and relaunch. Genuine absence returned 0, left the snapshot absent, imported defaults and relaunched Koko.
- Configured `swift build --build-tests && scripts/lint.sh`, E2E `bun run typecheck`, and `git diff --check main...HEAD` passed. No command timed out. The full suite belongs to delivery and owner-run live sign-off remains separate.
