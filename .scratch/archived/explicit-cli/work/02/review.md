VERDICT: APPROVED

Review of `git diff main...HEAD` on branch issue/02-window-is-required (d40e2fa..55884db).

## Acceptance criteria

- [met] `koko send <ws>` and `koko zone <n>` without `--window` are usage errors (exit 2) `<command> needs --window <key> or --window front`, before any connection, also with `--dry-run` (CommandParserTests). — `CommandParser.windowKey` (Sources/KokoCore/Command/CommandParser.swift:591-593) fails with `"\(command) needs --window <key> or --window front"` when the flag is absent. New test `CommandParserTests."send and zone without --window are a usage error, also with --dry-run"` (Tests/KokoCoreTests/CommandParserTests.swift:120-132) uses `expectUsage`, which checks the parse result, exit 2, the `koko: <problem>` stderr prefix and `!didAsk`, on six rows including `--dry-run`, `--json` and `--if-rev`. CommandParserTests passed when I ran it (34 tests).
- [met] `--window front` gives exactly today's no-`--window` request (`window: nil`), so the resolver, Engine and hotkey paths are unchanged (CommandParserTests; CommandRequestTests if the encoding is touched). — `if value == "front" { return .success(nil) }` (CommandParser.swift:594). `CommandRequest.send/zone` and their encoding are untouched; the diff touches no resolver, Engine or hotkey file. The rows in `CommandParserTests."send takes a workspace and zone a zone number, and --window front is the front-window request"` expect `.send(workspace:isDryRun:ifRevision:)`/`.zone(number:…)`, the convenience forms with `window: nil`. CommandParserTests, CommandRequestTests (14) and CommandResolverTests (68) all passed when I ran them.
- [met] `--window <key>` parses as today; `--window 0`, `--window -1`, `--window abc` stay usage errors with today's message, and `front` is accepted only lowercase. — The key branch is unchanged. Existing key rows still pass, and new rows cover `abc` and `0` ("needs a window key of 1 or more: …"), `-1` ("--window needs a value", as before, because MutationFlags reads a dash value as missing), and `Front`/`FRONT` (refused as non-keys) (CommandParserTests.swift:182-186).
- [met] Help: usage lines `koko send <workspace> --window <key|front> …` and `koko zone <n> --window <key|front> …`; the send/zone paragraph says the window is required and what `front` means, and no longer says what happens without it. `KokoCommandTests` updated. — Sources/KokoCore/ReadModel/KokoCommand.swift:21-22 and :90-102 ("--window is required.", "--window front names the front window of the focused display…"; no "without --window" text is left). KokoCommandTests asserts the usage lines (:191-199), and a new test at :203 asserts the paragraph and the absence of `without --window` and `[--window <key>]`. It passed (37 tests).
- [met] Every caller passes it: `e2e/src` (driver already passes keys; check `windowed` and tests), `scripts/`, `docs/spec/*.md` examples, `skills/koko/SKILL.md` (it already says "Name the window"; make the rule match: no implicit window exists any more). — `e2e/src/drivers/koko.ts:316-317` already pass `--window <key>`. The `windowed` probe (:380) matches the new usage lines, and the help fixture in `koko.test.ts:66-67` was updated. `scripts/smoke/cli.py:169,177,194` already pass `--window`. A grep of docs/, skills/, scripts/, README.md, Bundle/, Sources/ and e2e/src finds no `koko send`/`koko zone` invocation without `--window`. The remaining hits are headings, `--help` lists, test names and the e2e `oldHelp` fixture, which has to stay old. `skills/koko/SKILL.md:57` now says "there is no implicit window". `bun test src/drivers/koko.test.ts src/core/guard.test.ts`: 45 pass, 0 fail.
- [met] `docs/spec/cli.md` (`koko send`, `koko zone`, the command table) and `docs/spec/send-and-hotkeys.md` where it describes the CLI forms. — The cli.md changes cover the table rows :17 and :19, the send and zone sections (:154-157, :171-174), "What both share" (:186-190), "send and zone by window key" (:201), the focus bullet (:260), the exit-2 row (:628) and the Multiple displays bullet (:735). send-and-hotkeys.md :110 and :222 now give the `--window front` forms.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The targeted tests pass: CommandParserTests, KokoCommandTests, CommandRequestTests and CommandResolverTests (Swift), plus e2e `src/drivers/koko.test.ts` and `src/core/guard.test.ts`. `bun run typecheck` in e2e exited 0. The full suite is deliver's to run.

## Checks run in this review

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/CommandParserTests.swift`, exit 0 (34 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift`, exit 0 (37 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/CommandRequestTests.swift`, exit 0 (14 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/CommandResolverTests.swift`, exit 0 (68 tests).
- `cd e2e && bun test src/drivers/koko.test.ts src/core/guard.test.ts`, exit 0 (45 pass).
- `cd e2e && bun run typecheck`, exit 0.
- The runner stopped no command at its bound (no exit 124).

The test verdict rests on these test files: Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoCoreTests/CommandRequestTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, e2e/src/drivers/koko.test.ts and e2e/src/core/guard.test.ts.

## Findings

1. nit, Tests/KokoPlatformTests/EngineRequestTests.swift (test names cited at docs/spec/cli.md:190 and :698): `"koko send 2 sends the front window …"` and `"koko zone 1 snaps the front window …"` still name the old command form. These tests build `window: nil` requests directly, so they still hold. Fix (optional, could go in a later Issue): rename them to `koko send 2 --window front …` / `koko zone 1 --window front …` and update the evidence lists in cli.md.
2. nit, Tests/KokoCoreTests/KokoCommandTests.swift:206-211: the paragraph assertion matches three lines of wrapped help text verbatim, so any rewrap of the help breaks it even when the meaning is unchanged. Fix (optional): assert on shorter phrases that fit on one line, such as `"--window front names the front window of the focused"`.

No blocker or major findings. The diff stays in scope: parser, help, the two test files, the e2e help fixture, the docs and the skill, plus the workflow's discovery record. `helpOrDisplay` and `CommandRequest` are untouched, as the Issue notes ask.

## Resolution

1. Fixed. The tests are now `EngineRequestTests."koko zone 1 --window front snaps the front window and answers after the write"` and `EngineRequestTests."koko send 2 --window front sends the front window and answers after the write"`; the evidence lists at docs/spec/cli.md:190 and :698 name them.
2. Fixed. The help assertion in `KokoCommandTests."help says --window is required on send and zone and what front means, not what omitting it does"` now checks three phrases that each sit on one line of the help.
