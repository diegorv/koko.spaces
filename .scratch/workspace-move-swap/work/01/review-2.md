VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff 00f56ee..HEAD` (commit a595cc4) on branch issue/01-move-hides-swap-is-explicit. The fix touches `Sources/KokoPlatform/Engine/EventLogLine.swift` (a doc comment), `skills/koko/SKILL.md` (one list line) and the review file's `## Resolution`.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | The smoke check does not check the announce | rejection stands | A script cannot read the HUD. `scripts/smoke/displays.py` checks the move and prints the expected HUD line. Step 3 of the Issue's Hand check asks the owner to check the HUD line. |
| 2 | nit | The `kind` doc comment says "both display keys for a swap" only | resolved | EventLogLine.swift:71-73 now reads "both display keys for a move or a swap", which matches the `.moveWorkspaceToDisplay` case at :101-102. The change is to the comment only, no code changed. |
| 3 | nit | The SKILL.md `--display` list leaves out `swap` | resolved | skills/koko/SKILL.md:56 now lists `swap` after `move-workspace`, which matches the next sentence ("`move-workspace` and `swap` always require it"). No test asserts SKILL.md text (grep of Tests, e2e/src and scripts finds none). |
| 4 | nit | The `chance(50)` RNG draw in RandomEngineRun | rejection stands | The review asked for no change, and none was made. RandomEngineRun.swift is not in the fix diff. |

## Acceptance criteria re-checked

- [met] `EventLogLine` prints `moveWorkspaceToDisplay from <key> to <key>` (test). — The fix changed only the doc comment above `kind`. The case at EventLogLine.swift:101-102 is unchanged, and `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` passes 13 tests (exit 0).
- [met] Docs updated as listed under Docs: ADR-0014 (amending ADR-0010 and ADR-0011, headers marked), GLOSSARY, cli.md, README.md, displays.md, send-and-hotkeys.md, switching-and-show-all.md, future-candidates.md, skills/koko/SKILL.md, the comments named under The CLI, smoke displays.py and smoke.sh, the e2e driver. — The only doc changed by the fix is SKILL.md:56, which now names `swap` in the `--display` list. The rest is unchanged since round 1, which marked it met.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` (bound 300 s): exit 0, 13 tests pass.
- No regressions or scope creep: the diff after the review is two comment/doc lines plus the review's Resolution section. No test was weakened or deleted.
- No command was stopped at its bound (no exit 124).
- Not run: the full suite (deliver's), `scripts/smoke.sh displays`, and the owner's hand check on more than one display.

## Findings

None open or new.
