VERDICT: APPROVED

Re-review, round 2, of the fixes after 40ed703 (the commit that added review.md): commit 8624b6a on issue/02-window-is-required.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | nit | EngineRequestTests names for send/zone still used the old command form | resolved | Tests/KokoPlatformTests/EngineRequestTests.swift:700 and :737 are now `koko zone 1 --window front snaps the front window and answers after the write` and `koko send 2 --window front sends the front window and answers after the write`. docs/spec/cli.md:190 and :698 cite the new names. A grep outside `.scratch/` finds no old name left. The old names remain only in earlier workflow records, which are history. Both tests pass under the new names (EngineRequestTests, 62 tests, exit 0). The bodies are unchanged. |
| 2 | nit | Help paragraph assertion matched three wrapped lines verbatim | resolved | Tests/KokoCoreTests/KokoCommandTests.swift:205-207 now checks three phrases. Each one sits on a single line of the help (Sources/KokoCore/ReadModel/KokoCommand.swift:96, :97, :98). Together they still cover what `front` means: the front window of the focused display, the one the hotkeys act on, and the terminal case. The `--window is required.` check and the three negative checks (`without --window`, `Without --window`, `[--window <key>]`) are kept, so the test still fails if the help goes back to the old text. KokoCommandTests passes (37 tests, exit 0). |

## Acceptance criteria re-checked

- [met] Help: usage lines `koko send <workspace> --window <key|front> …` and `koko zone <n> --window <key|front> …`; the send/zone paragraph says the window is required and what `front` means, and no longer says what happens without it. `KokoCommandTests` updated. — The help text is unchanged by the fix. KokoCommandTests still asserts the usage lines, "--window is required.", three per-line phrases about `front`, and that no `without --window`/`[--window <key>]` text is present. It passes (37 tests, exit 0).
- [met] `docs/spec/cli.md` (`koko send`, `koko zone`, the command table) and `docs/spec/send-and-hotkeys.md` where it describes the CLI forms. — The fix changes only the two evidence lists in cli.md (:190, :698), to the renamed test names, which exist and pass. No other spec text changed.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The targeted tests for the fixed files pass: KokoCommandTests (37) and EngineRequestTests (62). `bun run typecheck` in e2e exited 0. The full suite is deliver's to run.

## Checks run

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift`, exit 0 (37 tests).
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineRequestTests.swift`, exit 0 (62 tests).
- `cd e2e && bun run typecheck`, exit 0.
- The runner did not stop any command at its bound (no exit 124).

## Findings

None open or new. The fix commit changes only two test names, one test's assertions (made narrower per line, with no check dropped), and two evidence lines in cli.md. It adds no scope and no source code.
