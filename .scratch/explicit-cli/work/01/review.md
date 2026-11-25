VERDICT: APPROVED

Review of `git diff main...HEAD` (570296b, 1450207, 5a85f74) on branch issue/01-display-is-required.

## Acceptance criteria

- [met] Each of `switch`, `new`, `delete`, `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `save`, `seat`, `unseat` without `--display` is a usage error (exit 2) `<command> needs --display`, printed before any connection to the app, also with `--dry-run` (CommandParserTests, one parameterized test). — `CommandParser.swift` adds `guard let display = flags.values["--display"] else { return .usage(problem: "<command> needs --display") }` in all 11 parsers (diff lines 85, 258, 296, 317, 338, 367, 464, 491, 518, 544, 565). `CommandParserTests."a display-scoped command without --display is a usage error, also with --dry-run"` covers 11 commands × {plain, --dry-run}; `expectUsage` asserts parse == usage, status 2, stderr prefix `koko: <problem>` and `!didAsk`. CommandParserTests passed (33 tests). Probe on `.build/debug/koko`: `switch 2` → "koko: switch needs --display", exit 2; `new --dry-run` and `seat com.a 2 --dry-run` → exit 2 with their messages; `variant-delete 2 --dry-run --json` → `{"error":{…"code":"usage","message":"variant-delete needs --display"},"ok":false}`.
- [met] With `--display` each parses as today; `--display focused`, `main`, an ordinal and a key all still resolve (existing resolver tests keep passing; one parser test per selector kind on `switch`). — The existing parser rows now pass `--display` and expect the same requests with that display; `CommandParserTests."switch takes each kind of display selector"` covers `focused`, `main`, `2` and `displayKey`. `CommandResolver` is untouched; CommandResolverTests passed (68 tests).
- [met] `--help` for each command still works without `--display`. — Every parser checks `--help`/`-h` before the guard; `CommandParserTests."a display-scoped command's --help needs no --display"` covers all 11 with `--help` and `-h`. Probe: `koko unseat --help` exit 0.
- [met] The help (`KokoCommand.help`): each usage line shows `--display <display>` as required (no brackets), and the paragraphs say "--display is required; focused names the display a hotkey acts on" instead of "(the default: …)". `KokoCommandTests` updated. — All 11 usage lines drop the brackets (`KokoCommand.swift` diff); the switch, delete, new, template/variant/save, variant-* and seat/unseat paragraphs carry the sentence. `KokoCommandTests."help shows --display as required on each display-scoped usage line"` (11 cases) and `."help says --display is required and focused names the hotkey's display, never a default"` (asserts no `[--display`, no "by default", no "the default"). KokoCommandTests passed (36 tests).
- [met] Every caller that omitted `--display` passes it: `e2e/src` (the driver already scopes these, check `displayScoped` and its tests), `scripts/`, `docs/spec/*.md` examples, `skills/koko/SKILL.md` (commands list, rules, worked example), the Raycast examples in `docs/spec/cli.md`. — `e2e/src/drivers/koko.ts:127` `displayScoped` holds all 13 display commands and `checkDisplay` throws without `--display` (`koko.test.ts:207` test); only its message text changed. `scripts/smoke/cli.py` already passes `--display main`; `kk.switch` uses `koko://`. Grep over docs/spec, skills, scripts, e2e/src finds no concrete invocation of the 11 commands without `--display`. Example edits in `build-mode-and-templates.md:141` (`unseat`), `workspaces.md:128` (`delete`), `switching-and-show-all.md:34`. SKILL.md commands list, rules and the `variant-add` rule updated; worked example (SKILL.md:132-141) already passes `--display`. Raycast example (cli.md:87) already `--display main`. Swift test callers through the parser (`LiveCommandSocketTests.swift:288`, KokoCommandTests runs) pass `--display`.
- [met] `docs/spec/cli.md`: each command's section, the `--display` bullet, the command table; a line in the CLI spec's decisions that this replaces the "defaults to the focused display" rule (cite this Issue). — Command table rows (cli.md:14, 23, 25-33), each section's usage block and "focused by default" prose, the `focused` selector bullet (cli.md:585) and the Multiple displays bullet (cli.md:735) updated. Decision line: `.scratch/cli-evolution/spec.md:296` (Owner answers) now says "Replaced by explicit-cli Issue 01 (2026-11-24)", and cli.md:78 cites "explicit-cli Issue 01, which replaces cli-evolution's 'no `--display` means the focused display'". The exit-code table row was missed (finding 1).
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — Targeted tests pass: CommandParserTests (33), KokoCommandTests (36), LiveCommandSocketTests (14), CommandResolverTests (68), `e2e/src/drivers/koko.test.ts` (16 pass, 0 fail), `bun run typecheck` exit 0. The full suite is deliver's to run.

## Findings

1. minor — docs/spec/cli.md:628 — The exit-2 row of the exit-code table still lists only "`move-workspace` or `swap` without `--display` (with `--dry-run` too)" as a usage error. That is now wrong for the other 11 commands. Fix: say "a display-scoped command (`switch`, `move-workspace`, `swap`, `delete`, `new`, `template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat`, `unseat`) without `--display` (with `--dry-run` too)".
2. minor — docs/spec/build-mode-and-templates.md:223 — The "The CLI" bullet under Multiple displays still says `koko template`, `koko variant` and `koko save` act on the display named "(`--display`, the focused display by default)". There is no default any more. Fix: "(`--display`, required; `focused` names the focused display)", as the Variants bullet two lines above already reads.
3. nit — Sources/KokoCore/ReadModel/KokoCommand.swift:147 — After the edit, the variant-add paragraph wraps badly: "becomes the active one and no window moves. koko" ends a short line and "variant-rename" starts the next. Fix: re-wrap the paragraph so `koko variant-rename` stays together.
4. nit — .scratch/cli-evolution/spec.md:103 — The cli-evolution Contract still says "`focused` is the default." The Owner answers line (:296) now records the replacement, so this is a historical spec and needs no change. A pointer to explicit-cli Issue 01 would stop a reader from taking it as current. Optional.

Scope: the edit to cli-evolution's release gate item 3 (`--display focused` in the hand check) sits outside the Issue's list of callers. It is needed so that hand check still runs, so it is not scope creep. CLAUDE.md's surgical-change rule is respected: no unrelated code changed.

## Checks run by this review

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/CommandParserTests.swift`: exit 0, 33 tests passed.
- `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift`: exit 0, 36 tests passed.
- `scripts/test-file.sh Tests/KokoPlatformTests/LiveCommandSocketTests.swift`: exit 0, 14 tests passed.
- `scripts/test-file.sh Tests/KokoCoreTests/CommandResolverTests.swift`: exit 0, 68 tests passed (resolver nil handling unchanged).
- `cd e2e && bun test src/drivers/koko.test.ts`: exit 0, 16 pass, 0 fail; `bun run typecheck`: exit 0.
- Probe: `.build/debug/koko` with `switch 2`, `new --dry-run`, `seat com.a 2 --dry-run` (exit 2 and the right messages), `unseat --help` (exit 0), `switch 2 --display` ("--display needs a value"), `delete 3` ("delete needs --yes", so the existing order is kept), `variant-delete 2 --dry-run --json` (usage JSON).
- The test verdict rests on: CommandParserTests, KokoCommandTests, LiveCommandSocketTests, CommandResolverTests, e2e/src/drivers/koko.test.ts.
- No command was stopped by the runner at its bound (no exit 124).
- Not run: the full suite (deliver's), and the installed CLI by hand.

## Resolution

All four findings fixed, none rejected.

1. `docs/spec/cli.md` exit-2 row lists every display-scoped command without `--display` as a usage error.
2. `docs/spec/build-mode-and-templates.md` "The CLI" bullet reads "(`--display`, required; `focused` names the focused display)".
3. `KokoCommand.swift` variant-add/rename/delete paragraph re-wrapped so `koko variant-rename` stays on one line. KokoCommandTests pass (36), typecheck exit 0.
4. `.scratch/cli-evolution/spec.md:103` points to explicit-cli Issue 01 as the replacement.
