# Change-cost refactor

Eleven small Issues that make the next Event, the next CLI command and the next change to the Engine's step cheaper, without changing what koko does. A twelfth was closed before it was built. The plan and its reasons are in [spec.md](spec.md). Each Issue has a discovery in `work/NN/discovery.md`, read from the code at eb97bf0a, and an independent review in `work/NN/ticket-review.md`, whose findings are applied; [work/set-review.md](work/set-review.md) reviews the set. Nothing was built or run to write them.

## Filed

| Issue | What | Blocked by | Can start |
|---|---|---|---|
| [01](issues/01-a-request-codes-its-dry-run-and-revision-flags-through-one-helper.md) | A request codes its dry-run and if-revision flags through one helper | none | now |
| [02](issues/02-a-command-opens-through-one-parser-helper.md) | A command opens through one parser helper | none | now |
| [03](issues/03-a-table-test-pins-what-each-event-answers.md) | A table test pins what each Event answers to four lists | none | now |
| [04](issues/04-an-event-declares-its-traits-once-beside-the-enum.md) | An Event declares its traits once, beside the enum | 03 | after 03 |
| [05](issues/05-the-engine-names-its-two-event-policies.md) | The Engine names its two Event policies | none | now |
| [06](issues/06-the-random-run-checks-that-effects-and-visibility-agree.md) | The random run checks that effects and stored visibility agree | none | now |
| [07](issues/07-the-invariants-are-one-function-per-group.md) | The invariants are one function per group | none | now |
| [08](issues/08-a-window-s-last-shown-frame-has-one-definition.md) | A window's last shown frame has one definition | none | after `bug-audit-2026-11-30` 09 has merged |
| [09](issues/09-a-test-pins-the-order-of-settings-writes-state-writes-and-dispatch.md) | A test pins the order of settings saves, state writes and dispatch | none | now |
| [10](issues/10-one-pure-decision-says-how-the-settings-follow-an-event.md) | One pure decision says how the settings follow an Event | — | `wontfix` |
| [11](issues/11-the-engine-s-step-ends-in-one-of-three-named-endings.md) | The Engine's step ends in one of three named endings | 05, 09 | after `log-architecture-2026-12-03` 04 has merged |
| [12](issues/12-apply-is-one-line-per-event.md) | The reducer's `apply` is one call per Event | 04, 08 | after `log-architecture-2026-12-03` 02 and 03 have merged |

## How to run it

Relay's `Blocked by` takes numbers from this folder only, and relay-lite treats every status except `resolved` and `wontfix` as to do. Three Issues wait for work in another folder (08, 11, 12), so start what can start by number:

`/relay-lite:run change-cost-refactor 01 02 03 04 05 06 07 09`

Do not run the whole folder until the Issues named in the **Order** lines of 08, 11 and 12 have merged. Each of the three carries a gate sentence that tells a build which picks it early to refuse.

Do not run this folder and `log-architecture-2026-12-03` at the same time: Issue 05 edits lines next to the log calls that folder's Issue 04 moves, and a conflict at delivery blocks an Issue. That folder's Issue 10 deletes the log line builder's named-display list (the owner dropped the ` not connected` marker on 2026-12-03), so Issues 03 and 04 here cover four lists, not the five the spec counts; either landing order works. Issue 09 here should land before that folder starts: it is the net for its Issue 04.

If time is short, the reviews name what to cut first: Issue 11 (low risk, modest value), then 08 (about 30 lines; remove its number from 12's `Blocked by`), then 12 (a tidy).

## Where the Issues depart from the spec

The discoveries and the reviews corrected the spec in these places; the Issues follow the code.

- The `arrangement` request already has a literal wire test. Issue 01 pins instead that a request without `dryRun` is refused, which no test showed.
- 22 parse functions fit one opening helper, not 27, and the helper also takes whether the command refuses `--display` (Issue 02).
- The level and switch lists of the log line builder are already exhaustive; three of the five lists use `default:` (Issues 03 and 04). The Engine's two lists have their own table in Issue 05.
- Three `default:` lists over `Event` stay after this effort (the action lines, the switch check, the front-window check), so the count ends at 3 and not 0, and user story 10 is met in part.
- `logging-audit-2026-12-02` Issue 11 has landed (f069ca3b) and no Issue waits for it.
- Issues 05 and 09 build before `bug-audit-2026-12-01` Issue 10 and do not wait for it. That Issue changes the order of the settings and state writes at a renumber on purpose and updates Issue 09's test in its own change.
- Issue 10 is `wontfix`: measured, the pure settings decision would raise the step's cognitive complexity. User story 24 is not met.
- Issue 07 builds no replay: the reducer never calls the invariants, and every reducer fix would have to regenerate the fixture. Issue 12 records one on its own branch and deletes it before merging.
- The spec's M3 Issue was split in two: the invariant split touches no file a pending Issue edits (07); the last shown frame does (08).
- The invariant groups are contiguous ranges in today's order, and three of them stay over cognitive complexity 15 after a pure move (Issue 07).
- A quit checks for a stopped dispatcher before its restores, not after the state write (Issue 11).
- `apply` is one call per case on two lines, not one line (Issue 12).
- `scripts/health.sh` prints no cognitive complexity. The Issues measure it with `lizard -l swift -Ecognitive`.

## For the owner to decide

Found while reviewing, outside this effort:

- A rule set by the CLI on a new workspace's number while its name prompt is open stays on a free number after a Cancel (Issue 05, Problem and evidence).
- An observation lists the restores of its fills before the parks of its comeback but writes them after. A window in both would end parked on the desk while stored as shown. Unproven; Issue 06's check may reach it (Issue 06, Problem and evidence).

## Measures

Record here as the Issues land. Cognitive complexity from `lizard -l swift -Ecognitive`; duplicated lines from `scripts/health.sh`.

| | Baseline (d89ec751) | After |
|---|---|---|
| Engine's step, cognitive complexity | 43 | |
| `apply`, cognitive / cyclomatic | 32 / 76 | |
| `invariantViolations`, cognitive | 117 | |
| `default:` or `if case` lists over `Event` (of the five this effort names) | 5 | |
| Parser lines flagged as duplicated | 558 of 1,008 | |
| Request lines flagged as duplicated | 164 of 599 | |
