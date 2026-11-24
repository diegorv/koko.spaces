VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `MutationFlags.read` (Sources/KokoCore/Command/CommandParser.swift:212) appends every argument after `--` as an operand and returns; `parseRename` (:115) checks `--help`/`-h` only in `arguments.prefix { $0 != "--" }`. New CommandParserTests rows `["rename","2","--json","--","-wip"]` and `["rename","--","2","--help"]` (Tests/KokoCoreTests/CommandParserTests.swift:186-193) would fail on the old code (`--` was "unknown option", and `--help` anywhere returned help); CommandParserTests passes now. Help text (KokoCommand.swift:65) and docs/spec/cli.md `### koko rename` document `--`. |
| 2 | nit | rejection stands | No change asked; the finding itself said the test checks the same thing. |
| 3 | nit | resolved | docs/spec/cli.md `### koko show-all` Evidence now names the two CommandParserTests and the CommandRequestTests wire-format test; all three names exist (CommandParserTests.swift:200, :218; CommandRequestTests.swift:71). |
| 4 | nit | rejection stands | Optional by the finding; both wordings exit 2 as the Issue asks, and discovery.md records the choice. |

## Acceptance criteria re-checked

- [met] Test first: every case named in Notes fails before the change and passes after. — The fix adds two rows that fail on the pre-fix parser by reading the old code path (`--` hit the unknown-option case; `--help` anywhere returned help) and pass now: `scripts/test-file.sh Tests/KokoCoreTests/CommandParserTests.swift` exit 0 (11 tests). No existing test was changed or removed.
- [met] Guard (passes before and after): `DeleteTests`, `DeleteConfirmationModelTests` and `ShowAllTests` pass unchanged. So do `StatusMenuModelTests` and the `KokoCommandTests` help cases. The menu's Delete and its alert behave as before. — The fixes touch none of the guard files or the code they cover (diff 9ccde55..HEAD: CommandParser.swift, KokoCommand.swift help text, CommandParserTests, docs/spec/cli.md). `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift` exit 0 (26 tests) after the help-text change.
- [met] `docs/spec/cli.md` gains: — The rename section gains the `--` rule; the show-all Evidence line now cites its parser and wire-format tests; every cited test name exists. The rest is unchanged from round 1, where it was met.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0; CommandParserTests, KokoCommandTests and CommandRequestTests each exit 0 via `scripts/test-file.sh`. The full suite is deliver's to run.

## Findings

1. nit — Sources/KokoCore/Command/CommandParser.swift:212. `--` now ends the options for every command that uses `MutationFlags.read` (switch, send, zone, delete), but docs/spec/cli.md documents it only for rename, and those commands still look for `--help`/`-h` in all their arguments, so `koko switch -- --help` prints help. Since rename can now create a name that starts with `-`, selecting that workspace by name (`koko switch -- -wip`, `koko delete --yes -- -wip`) relies on this undocumented behaviour. Fix (optional): either leave it (`id:<n>` always works) or add one line on `--` to the selector section of docs/spec/cli.md.

## Checks run

- `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh` on Tests/KokoCoreTests/CommandParserTests.swift (11), KokoCommandTests.swift (26), CommandRequestTests.swift (7): each exit 0, read from its own exit status.
- Full suite not run: deliver runs it.
- Scope: the fix commit c5ae85e touches only the parser, the rename help text, its test file, docs/spec/cli.md and review.md's Resolution. No test weakened or deleted.
