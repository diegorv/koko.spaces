# Change-cost refactor

Twelve small Issues that make the next Event, the next CLI command and the next change to the Engine's step cheaper, without changing what koko does. The plan and its reasons are in [spec.md](spec.md). Each Issue has a discovery in `work/NN/discovery.md`, read from the code at eb97bf0a. Nothing was built or run to write them.

## Filed

| Issue | What | Blocked by | Can start |
|---|---|---|---|
| [01](issues/01-a-request-codes-its-dry-run-and-revision-flags-through-one-helper.md) | A request codes its dry-run and if-revision flags through one helper | none | now |
| [02](issues/02-a-command-opens-through-one-parser-helper.md) | A command opens through one parser helper | none | now |
| [03](issues/03-a-table-test-pins-what-each-event-answers.md) | A table test pins what each Event answers to five lists | none | now |
| [04](issues/04-an-event-declares-its-traits-once-beside-the-enum.md) | An Event declares its traits once, beside the enum | 03 | now |
| [05](issues/05-the-engine-names-its-two-event-policies.md) | The Engine names its two Event policies | none | after `bug-audit-2026-12-01` 10 |
| [06](issues/06-the-random-run-checks-that-effects-and-visibility-agree.md) | The random run checks that effects and stored visibility agree | none | now |
| [07](issues/07-the-invariants-are-one-function-per-group-under-a-replay-net.md) | The invariants are one function per group; a replay guards the reducer | none | now |
| [08](issues/08-a-window-s-last-shown-frame-has-one-definition.md) | A window's last shown frame has one definition | 07 | after `log-architecture-2026-12-03` 02 and 03, `bug-audit-2026-11-30` 09 |
| [09](issues/09-a-test-pins-the-order-of-settings-writes-state-writes-and-dispatch.md) | A test pins the order of settings writes, state writes and dispatch | none | after `bug-audit-2026-12-01` 10 and 14 |
| [10](issues/10-one-pure-decision-says-how-the-settings-follow-an-event.md) | One pure decision says how the settings follow an Event | 05, 09 | after `log-architecture-2026-12-03` 04, `bug-audit-2026-12-01` 10 and 14 |
| [11](issues/11-the-engine-s-step-ends-in-one-of-three-named-endings.md) | The Engine's step ends in one of three named endings | 10 | after 10 |
| [12](issues/12-apply-is-one-line-per-event.md) | The reducer's `apply` is one line per Event | 04, 08 | after `log-architecture-2026-12-03` 02 and 03 |

## Waiting on Issues outside this folder

Relay's `Blocked by` takes numbers from this folder only. The six Issues that wait for work in another folder (05, 08, 09, 10, 11, 12) are filed as `needs-triage`, so a relay run here builds only what can start: 01, 02, 03, 04, 06 and 07. When the Issues named in an Issue's **Order** line are resolved, set it to `ready-for-agent`.

## Where the Issues depart from the spec

The discoveries corrected the spec in these places; the Issues follow the code.

- The `arrangement` request already has a literal wire test. Issue 01 pins instead that a request without `dryRun` is refused, which no test showed.
- 22 parse functions fit one opening helper, not 27, and the helper also takes whether the command refuses `--display` (Issue 02).
- The level and switch lists of the log line builder are already exhaustive; three of the five lists use `default:` (Issues 03 and 04). The Engine's two lists are pinned by their own exhaustive switches in Issue 05, not by Issue 03's table.
- `logging-audit-2026-12-02` Issue 11 has landed (f069ca3b) and no Issue waits for it.
- `bug-audit-2026-12-01` Issue 10 changes the order of the settings and state writes at a renumber. The spec's "same moments as today" means the moments that Issue leaves (Issues 05, 09 and 10 wait for it).
- A quit checks for a stopped dispatcher before its restores, not after the state write (Issue 11).
- The spec's M3 Issue was split in two: the replay and the invariant split touch no file a pending Issue edits (07); the last shown frame does (08).
- The invariant groups are contiguous ranges in today's order, so three desk-like invariants stay in the group after the numbers (Issue 07).
- The settings decision returns a patch and not a whole settings value, and is called once per step (Issue 10).

## Measures

Record here after each milestone, from `scripts/health.sh`:

| | Baseline (d89ec751) | After |
|---|---|---|
| Engine's step, cognitive complexity | 43 | |
| `apply`, cognitive / cyclomatic | 32 / 76 | |
| `invariantViolations`, cognitive | 117 | |
| `default:` or `if case` lists over `Event` | 5 | |
| Parser lines flagged as duplicated | 558 of 1,008 | |
| Request lines flagged as duplicated | 164 of 599 | |
