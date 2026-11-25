# Issue 01 discovery: --display is required

## Files that change

- `Sources/KokoCore/Command/CommandParser.swift`: `parseSwitch` (:67), `parseDelete` (:236), `parseNew` (:274), `parseTemplate` (:296), `parseVariant` (:316), `parseSave` (:338), `parseVariantAdd` (:438), `parseVariantRename` (:461), `parseVariantDelete` (:488), `parseSeat` (:512), `parseUnseat` (:536). Each gets `guard let display = flags.values["--display"] else { return .usage(problem: "<command> needs --display") }` right before it builds the request, as `parseMoveWorkspace` (:100) does. `--help` is checked first in every parser, so help still works without `--display`. Doc comments: usage line without brackets, and a note that `CommandRequest` keeps `display: String?` for the Engine and tests; only the parser requires it.
- `Sources/KokoCore/ReadModel/KokoCommand.swift` `help` (:15-185): the 11 usage lines drop the brackets; the switch paragraph (:66) and every "(focused by default)" (:115, :123, :133, :144, :158) become "--display is required; focused names the display a hotkey acts on" (wording per paragraph).
- Tests: `Tests/KokoCoreTests/CommandParserTests.swift` (new parameterized test, one parser test per selector kind on `switch`, `--display` added to every row that parses to a request), `Tests/KokoCoreTests/KokoCommandTests.swift` (help usage-line assertions, any run without `--display`).
- Docs: `docs/spec/cli.md` (command index rows 14, 23, 25-33; each section's usage block and "`focused` by default" prose: :71, :282, :287, :316, :319, :373-377, :397-400, :423-428, :459-463; the display selector bullet `focused`, the default :584; the Multiple displays bullet :733; the switch section gains the usage-error sentence). `skills/koko/SKILL.md` (commands list, the "On two displays" rule). `docs/spec/switching-and-show-all.md:34` ("`koko switch` without `--display`"), `docs/spec/build-mode-and-templates.md:141,217`, `docs/spec/workspaces.md:128` (command forms without `--display`).
- `e2e/src/drivers/koko.ts:247`: the `checkDisplay` HarnessBug text says "the default is the focused display", now false. The driver already scopes every display command (`displayScoped`, tests in `koko.test.ts:209`); no caller change.
- `scripts/smoke/cli.py` already passes `--display main` to every display-scoped call; no change.
- `.scratch/cli-evolution/spec.md:296` (Owner answers, the "No `--display` means the focused display" rule): a line that explicit-cli Issue 01 replaces it.

## Plan

1. Red: parameterized `CommandParserTests` test over the 11 commands with otherwise valid args, with and without `--dry-run`: usage `<command> needs --display`, exit 2, never asks. Plus one `switch` parse test per selector kind (`focused`, `main`, ordinal, key). Run, see it fail.
2. Green: the guard in the 11 parsers; fix the existing parser rows that relied on the default.
3. Help text and `KokoCommandTests`.
4. Docs, skill, e2e message, cli-evolution decision line.
5. Targeted checks: typecheck + lint, `CommandParserTests`, `KokoCommandTests`, `CommandResolverTests`, `e2e/src/drivers/koko.test.ts`.

## Prior art

- `CommandParserTests."move-workspace without --display, without a workspace or with a flag it does not take is a usage error"` and `expectUsage(_:problem:)`: the shape for the new test.

## Risks

- Order of checks: the guard goes last (as on `move-workspace`), so `delete 3` with no `--yes` still says "delete needs --yes" and existing usage rows keep their messages.
- `koko://` and hotkeys do not go through `CommandParser`; the resolver's nil handling stays.

## Defaults taken

- "The CLI spec's decisions" read as `.scratch/cli-evolution/spec.md`'s Owner answers, where the rule lives; `docs/spec/cli.md` has no decisions section, so it also gets a sentence in the `koko switch` section and the selector bullet citing this Issue.
