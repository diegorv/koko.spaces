Lines at eb97bf0a. `CommandParser.swift` is 1008 lines; `CommandParserTests.swift` is 1335. Nothing was built or run.

## Disagrees with the spec

- The spec says 27 copies of the opening. There are 27 `MutationFlags.read` calls, but only 22 functions have the whole opening and fit one helper (list below). Six do not, and `parseRules` (:473) has no read at all.
- The spec says the helper takes only the scope of the help check. Ten of the 22 also refuse `--display` between the help check and the read, with the same scope as their help check: `send`, `zone` through `helpOrDisplay` (:165, :191, :932), anywhere; eight workspace-scoped commands through `displayGiven` (:924), before `--`. The order is help, then display, then read, so the refusal cannot stay in the command's body. The helper needs a second parameter.
- The `--if-rev` read is not in the opening. `flags.values["--if-rev"]` sits in each request build, at the end. The opening only lists `--if-rev` in the value flags (every one of the 22 does).

## Files that change

- `Sources/KokoCore/Command/CommandParser.swift`: one private helper next to `MutationFlags` (:935-), two private nested enums, and the 22 functions below shortened to the helper call plus their own checks.
- `Tests/KokoCoreTests/CommandParserTests.swift`: two pinning tests for the `--help` scopes (below). No existing test changes.
- `KokoCommandHelp` (`Sources/KokoCore/ReadModel/KokoCommandHelp.swift`, `forArguments` :77, `topic` :68) is untouched. The parser only returns `.help`; `KokoCommand.run` prints the text (`KokoCommand.swift:37, :42`).

Fits (22). Anywhere, `arguments.contains("--help"|"-h")` (11): switch :101, move-workspace :122, swap :145, send :165, zone :191, focus :221, focus-display :244, renumber :293, delete :322, show-all :350, new :368. Before `--`, `prefix(while: != "--")` (11): rename :265, template :392, variant :416, save :444, rule-set :514, rule-remove :536, variant-add :736, variant-rename :764, variant-delete :796, seat :824, unseat :852.
What differs: extra value flags (`--display` 5, `--window` 2, `--workspace` 8, `--name`, `--into`, `--variant` 2); one boolean flag in seven (`--seat` zone, `--yes` delete and variant-delete, `--off` show-all, `--gather` variant, `--overwrite` save, `--switch` rule-set); operand count 0 (show-all, new), 1 (15) or 2 (rename, renumber, rule-set, seat, variant-rename); the nouns, and "needs" differing from "takes" (variant-rename: needs "a name or a number" at 0, "a name" at 1).
Checks that stay in the command: digits-only names, blank names, zone and window key numbers, bundle id shape, `--yes`, required `--display` or `--workspace`, `--into` against the deleted workspace, `--window` through `windowKey`. None sits between the read and the count check, so the helper can include the count.

Does not fit (6): rules :473 (help and no-arguments only, no read); log :483 (offline, no `--if-rev`, a `--dry-run` refusal before the count check); prefer :556 (count depends on `--clear`, :563-570); profile :579, arrangement :617, display-rule :671 (help checked on the full arguments, then a subcommand switch, then the read on `rest` with a computed command name; arrangement's and display-rule's counts depend on the subcommand).

## Plan (tests first, each seen failing)

1. Pin the two scopes, which no test does (see Risks): for each of the 11 anywhere commands, `[cmd, "--", "--help"]` is `.help`; for each of the 11 before-`--` commands, the same arguments are not `.help` (rename's `--help` operand at :300 is the model). Seen failing by flipping one function's scope, then reverted. Commit as `test:`.
2. Pin `switch takes one workspace: 2 3`, the only operand message of the 22 that no test spells out (`CommandParserTests.swift:62` echoes whatever the parser says; `KokoCommandTests.swift:608, :732` pin only "switch needs a workspace"). Seen failing on a changed word.
3. Add the helper and move the 11 anywhere functions, run `scripts/test-file.sh` on `CommandParserTests` and `KokoCommandTests`; then the 11 before-`--` functions; typecheck. One `refactor:` commit may hold both, since the tests are the net.
4. Run `scripts/health.sh` and record the duplicated parser lines (spec: 558 of 1,008 at d89ec751).

Proposed helper, private in `CommandParser`:
`opening(_ arguments:, command:, help: HelpScope, refusesDisplay: Bool = false, valueFlags: Set<String> = [], <the eight accepts* flags, defaulted, as MutationFlags.read has them>, missing: [String], takes: String) -> Opening`
- `HelpScope` is `.anywhere` or `.beforeDashes`. `Opening` is `.flags(MutationFlags)` or `.stop(Parsed)`; the caller does `switch ... { case .flags(let read): flags = read; case .stop(let parsed): return parsed }` (SW-40: no `default:`, SW-36: enums).
- It adds `--if-rev` to the value flags. `missing[count]` gives "\(command) needs \(missing[count])" for fewer operands than `missing.count`; more gives "\(command) takes \(takes): \(operands joined)". New and show-all use `missing: []`, `takes: "no arguments"`, which reproduces their text. Examples: swap `["a workspace"]`/`"one workspace"`; rename `["a workspace", "a name"]`/`"a workspace and a name"`; seat repeats `"a bundle id and a zone number"` twice.
- With `refusesDisplay`, `.anywhere` gives the focused-display text and `.beforeDashes` the workspace text, as today.

## Defaults taken (open questions)

- Pass the eight `accepts*` flags through as defaulted parameters, not a new option set: changing `MutationFlags.read` is outside this ticket. An option set would shorten the signature; say so if wanted.
- `refusesDisplay` is a Bool and the message follows the scope. Today the pairing is always anywhere with the focused-display text and before-`--` with the workspace text.
- The six commands that do not fit stay as they are. `profile` could call the helper with `rest`, but its help check would then run twice.
- No `docs/swift.md` rule asks for more than SW-19/20 (Swift Testing, sentence names), SW-29 (a doc comment on the helper, its contract is not obvious), SW-30 and SW-42 (nested private types, no new file).

## Risks

- `--help` after `--`: tests with it are one only, `["rename", "--", "2", "--help"]` at `CommandParserTests.swift:300`, for before-`--`. For anywhere there is none: `focus` at :757 and `send`/`zone` at :238-240 put `--help` before any `--`. The scope parameter is therefore unpinned for anywhere and for ten of eleven before-`--` commands until step 1.
- Order inside the opening is observable: help, display refusal, read (unknown option or missing value), count. The 10 display tests at :127-150 and :1049-1064 pin the refusal before a bad flag.
- Pending Issues: none touching these files. `logging-audit-2026-12-02` Issue 11 is resolved, 18 is ready-for-agent but names no parser or help file, 30 is needs-triage; `log-architecture-2026-12-03` Issues 01-04 do not mention the parser. `bug-audit-2026-12-02` has no ready-for-agent Issue; its Issue 10 (needs-triage) mentions `KokoCommandHelp.swift:681-682`, which this ticket does not edit. The Issues of 06, 16 and 21 that cite `CommandParser` are wontfix.
