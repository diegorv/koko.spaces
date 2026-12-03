# Review: 02, a command opens through one parser helper

**Verdict: ready after fixes.** Every count and line in the Issue and its discovery is right, and the proposed helper reproduces all 22 openings. The pinning tests miss the other scoped check the helper takes, the `--display` refusal, so a natural simplification would pass every criterion.

Read at the worktree HEAD (4b014d58, Sources same as eb97bf0a): all of `CommandParser.swift` and `CommandParserTests.swift`, the `KokoCommandTests.swift` usage pins, `KokoCommand.swift:36-42`, and every ready-for-agent Issue under `.scratch/`. Nothing was built or run.

## Verified

- 28 parse functions and 27 `MutationFlags.read` calls. `rules` has none (:473).
- 22 commands fit. Anywhere (11): :101, :122, :145, :165, :191, :221, :244, :293, :322, :350, :368. Before `--` (11): :265, :392, :416, :444, :514, :536, :736, :764, :796, :824, :852.
- 10 commands refuse `--display`: send and zone through `helpOrDisplay` (:932), the eight workspace-scoped ones through `displayGiven` (:924).
- Every one of the 22 lists `--if-rev` in its value flags. In every one, the count check comes right after the read. The six left out really differ: prefer's count depends on `--clear` (:563-570), and log refuses `--dry-run` before its count (:492).
- I checked the proposed `missing`/`takes` pair against all 22 count switches, and it reproduces each message. That includes rule-set's and seat's message repeated at 0 and 1 operands (:522, :833), variant-rename's two different "needs" (:773-774), and show-all's and new's "takes no arguments" with `missing: []` (:357, :375). The refusal text follows the scope in all 10.
- Tests: the only `--help` after `--` is rename's (`CommandParserTests.swift:300`). Every needs and takes message of the 22 is spelled out somewhere except `switch takes one workspace: 2 3`. The row at :62 only echoes what the parser says. `switch needs a workspace` is spelled out only in `KokoCommandTests.swift:608, :732`.
- Blockers: none is right. 01 touches other files. No ready-for-agent Issue names `CommandParser.swift`. `bug-audit-2026-12-01` 08 might touch `parseArrangement` (:653-657), which this Issue leaves alone.

## Major

**M1. The `--display` refusal's scope and its place after help are not pinned, and the Issue does not say they follow the help check.** `helpOrDisplay` looks for `--display` in all the arguments (:934), and `displayGiven` only before `--` (:925). No test puts `--display` after `--`: the only tests with `--` are :296, :300, :487, :622 and :1289-1324. Help before the refusal is pinned only for zone (:238), never for the before-`--` scope. So a helper that checks `--display` before `--` for both kinds, or checks it before help in the before-`--` branch, passes all four criteria while `send 3 --window front -- --display` and `template --display main --help` change their answers. That is the same kind of gap the Issue names for `--help`. In Decisions, replace the second bullet's first sentence with:

> - The helper takes the scope (anywhere in the arguments, or only before `--`) and whether the command refuses `--display`. The help check and the `--display` refusal both look in that scope, help first; the refusal's text follows the scope as today.

Add to criterion 1: "and three rows for the refusal: `send 3 --window front -- --display` is send's refusal; `template --workspace 2 -- --display` is the template request named `--display`; `template --display main --help` is help."

## Minor

**m1. The message half of criterion 1 makes the agent survey about 45 messages to find two, and its seen-failing step cannot apply.** A scope swap does not change a message. Replace that half with: "`switch` with no operand and `switch 2 3` give `switch needs a workspace` and `switch takes one workspace: 2 3` in `CommandParserTests`, seen failing on a changed word."

**m2. Criterion 4 covers only the parser tests,** but the full usage output and the only `switch needs a workspace` pin are in `KokoCommandTests`. Write: "every existing test is unchanged and green (at least `CommandParserTests` and `KokoCommandTests`)."

**m3. Make criterion 2 checkable.** Add: "`MutationFlags.read` is called by the helper and by log, prefer, profile, arrangement and display-rule only (6 calls; 27 today). `helpOrDisplay` and `displayGiven` are called only from the helper, or removed."

## Nit

**n1.** For the before-`--` commands, criterion 1 should ask for the exact result, not just "not help". Examples: `rule-remove -- --help` is the request with app `--help`, and `variant-delete -- --help` is `variant-delete needs --yes`.

**n2.** "The operand count with its two messages": rename, renumber and variant-rename have three. Say "its needs and takes messages". Also state that the helper adds `--if-rev` to the value flags itself, as the discovery proposes.

**n3.** Discovery, "Defaults taken", cites SW-42 for nested private types. SW-42 is the test-file layout rule (`docs/swift.md:117`). SW-30 covers it.

**n4.** Neither M1 Issue records the README's parser and request measures. Whoever merges the second of 01 and 02 should run `scripts/health.sh` and fill them in.

## Not checked

The `Opening` enum shape was not compiled. I did not check whether `bug-audit-2026-11-30` 05, which changes how the CLI names saved arrangements, will touch the parser's `arrangement` lines. It names only `CommandResolver.swift`.
