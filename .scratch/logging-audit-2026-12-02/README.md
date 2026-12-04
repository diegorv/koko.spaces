# Logging audit 2026-12-02

A read-only audit of how koko persists its logs and which code paths log nothing, run because the owner wants enough logs to debug any bug after the fact. Each file under `Sources/` was read in full by one agent, in 25 slices. Separate reviews covered the log pipeline (`work/persistence.md`) and the consumers of the logs: the e2e oracle, the docs and past Issues (`work/consumers.md`). A synthesis opened 229 of the cited sites again, dropped 1 claim and corrected 9.

Nothing was built, run or reproduced live, apart from the unified-store and day-file counts in `work/persistence.md`. The findings and their file:line evidence are in [report.md](report.md). The slice notes are in [work/](work/).

The owner decided on 2026-12-02 to file the Issues below as `needs-triage`.

## Decisions

| # | Question | Answer |
|---|---|---|
| D1 | Does the private part reach the day file? | Yes, in a separate `private` field, printed only by `koko log --private` (Issue 21). Decided by the owner |
| D2 | A verbose switch or always-on tiers? | Two always-on tiers: `events-*.jsonl` and `debug-*.jsonl` (Issue 06). Decided by the owner, then withdrawn on 2026-12-03 when 06 was closed `wontfix` |
| D3-D12 | Retention, e2e line shapes, bundle ids, core reasons, invariant check, the sink, CLI logging, test pollution, names in public text, `.info` | The report's recommendation (section 7), open at triage |

## Filed

| Issue | Outcome | Blocked by |
|---|---|---|
| [01](issues/01-record-identity-and-an-honest-reader.md) | `ready-for-agent`, cut at triage: every day-file record has a sequence number and a millisecond time, and `koko log` reports what it could not read | 22 |
| [02](issues/02-day-file-durability.md) | `ready-for-agent`, cut at triage: a quit waits, for at most 1 s, for the day-file writer | 01, 22 |
| [03](issues/03-keep-tests-out-of-kokos-unified-log.md) | `ready-for-agent`, cut at triage: a live run judges the events of koko's own process only | none |
| [04](issues/04-privacy-fixes-and-one-failure-helper.md) | `wontfix`, merged into 29: the mirror problem line and the day file's own error; the SW-28 clause went to 20 | none |
| [05](issues/05-route-every-logger-through-eventlog.md) | `wontfix`: Issue 22 routed every logger that matters | 01, 04 |
| [06](issues/06-debug-tier.md) | `wontfix`: withdraws D2; it answers none of the 15 replayed bugs | 01, 02 |
| [07](issues/07-effects-line-dispatcher-outcomes-level-rule.md) | `ready-for-agent`, cut at triage: an event whose effects the stopped dispatcher dropped says so in the day file | none |
| [08](issues/08-engine-state-diffs.md) | `wontfix`: Issues 24 and 27 write the diff lines; P2-81 went to 12 | 03 |
| [09](issues/09-invariant-check-in-production.md) | `ready-for-agent`, cut at triage: a broken state invariant is written once as a fault, naming the event that broke it | none |
| [10](issues/10-decision-notes-and-command-refusal-reasons.md) | `wontfix`: two switch cases went to 11, the `DecisionNotes` contract to 30 | 03 |
| [11](issues/11-core-refusal-notes-for-user-actions.md) | `ready-for-agent`, cut at review: a switch says what it did, and a send or zone hotkey that did nothing says why | none |
| [12](issues/12-launch-relaunch-quit-and-trust-decisions.md) | `ready-for-agent`, cut at review: a launch says whether it resumed the saved state, and what became of each saved window | 28 |
| [13](issues/13-observation-fill-and-display-change-decisions.md) | `ready-for-agent`, cut at review: a window koko does not manage says why, and a CoreGraphics id change is written | none |
| [14](issues/14-settings-state-json-and-the-variant-mirror.md) | `wontfix`, merged into 29: P2-93 and P1-41; 27 took the rest | 04, 05, 10 |
| [15](issues/15-accessibility-and-window-system-failure-lines.md) | `ready-for-agent`, cut at review: a failed move or focus names where it broke, and a failed AX registration is written | none |
| [16](issues/16-socket-server-and-cli-lines.md) | `wontfix`: Issue 22 logs the server's failures; the CLI side waits on `bug-audit-2026-12-02` Issue 08 | 01, 05 |
| [17](issues/17-app-shell-lines.md) | `wontfix`: rare dead ends that show on screen | 05 |
| [18](issues/18-hotkeys-mouse-tap-pointer-and-drag-outcomes.md) | `ready-for-agent`, cut at review: the mouse tap's re-enable, hotkey recording, a refused combination and the zone a drop highlighted | none |
| [19](issues/19-overlay-hud-snapshot-probes-and-service-lifecycle.md) | `wontfix`, merged into 29: `native tiling on/off` | 05, 06 |
| [20](issues/20-docs-and-specs.md) | `ready-for-agent`, cut at review: the docs read koko's own process, name SW-28's two public exceptions and state the log's multi-display status | none |
| [21](issues/21-the-day-files-keep-the-private-part.md) | `wontfix`, replaced by 22 | 01 |
| [22](issues/22-the-day-file-keeps-error-lines-private-parts-and-the-build.md) | MVP cut, Change 2: the Engine and root loggers reach the day file, the private part is kept, and each run starts with a launch record | none |
| [23](issues/23-the-day-file-names-the-effects-of-each-event-and-each-activation.md) | MVP cut, Change 1: each event with effects names them, and each activation names its pid and window | none |
| [24](issues/24-the-engine-writes-what-each-event-changed.md) | MVP cut, Change 3: the Engine writes what each event changed: windows, zone placements, workspace numbers, places, focus display, display changes, restore bursts and app answers | none |
| [25](issues/25-the-engine-writes-what-each-drag-did.md) | Added to the MVP by the owner: each drag says move or resize and where the drop ended | none |
| [26](issues/26-the-engine-writes-the-window-stacking-order.md) | Added to the MVP by the owner: the front-to-back order of the windows on each display, when it changes | none |
| [27](issues/27-the-day-file-keeps-variants-arrangements-profiles-and-what-the-json-files-hold.md) | Added by the owner after the MVP: changes to workspaces, variants, saved arrangements, profiles and the desk view, and what state.json and settings.json load, write and skip | none |
| [28](issues/28-a-gone-window-whose-place-was-filled-and-why-a-place-ended.md) | Added at the 2026-12-03 review: two Issue 24 lines that mislead, `gone -> forgotten` for a place filled in the same event and `expired` for every place that ended | none |
| [29](issues/29-small-log-fixes-mirror-problem-log-file-error-burst-settings-native-tiling.md) | Added at the 2026-12-03 review: the small fixes left from 04, 14 and 19 | none |
| [30](issues/30-a-window-that-did-not-fill-its-waiting-place-says-why.md) | `wontfix` here: moved to `bug-audit-2026-11-30` as Issue 13 (why a window did not fill its waiting place, with the open decision on the timed burst close) | none |

## MVP cut

On 2026-12-02 nine reviewers checked the 21 Issues against the code and against 15 real past bugs. A tenth agent then ranked a minimal first cut without the earlier session's view. Its verdict and the reviewers' notes are in [work/mvp-ranking/](work/mvp-ranking/ranking.md). It proposes three changes, filed as 22, 23 and 24. The owner then added display changes, zone placements and workspace numbers to 24, and filed 25 (drags) and 26 (stacking order). They land in number order. The owner then triaged 01 and 02, cut as the reviewers proposed, to run after 26. On 2026-12-03 the owner triaged 03, 07 and 09 the same way: 03 to the oracle's process term, 07 to P1-64, 09 to the minimal check. Section 8 of the ranking lists what to cut or correct in each of the other Issues.

## Review of the remaining Issues

On 2026-12-03, after 22-27, 01, 02, 03, 07 and 09 had landed, 20 agents reviewed the 15 open Issues against the code: a Sonnet reviewer, then an Opus verifier, per group ([work/review-2026-12-03/](work/review-2026-12-03/review.md)). The owner applied the outcome. 04, 05, 06, 08, 10, 14, 16, 17 and 19 are `wontfix`, with what was left of 04, 14 and 19 moved to 29. 11, 12, 13, 15, 18 and 20 were cut to small slices. 28 fixes two Issue 24 lines that mislead, and 30 holds Issue 13's Part B for the next reboot hand test.

## Other Issues

- Replaced: `e2e-events-source/issues/01` is `wontfix`. Its evidence, criteria and `E2E: zones-01` line moved to Issue 03.
- Replaced: Issue 21 is `wontfix`. Its criteria moved whole to Issue 22.
- Kept open, linked from the Issue that only logs around them:
  - `late-first-window/issues/01` (the AX registration retry), from 13 and 15;
  - `slow-app-moves/issues/01`, from 15, which edits the same failure line;
  - `bug-audit-2026-12-01/issues/05` (the settings write that drops data), from 14, now `wontfix`;
  - `bug-audit-2026-12-02/issues/08` (CLI connect errors), from 16, now `wontfix`;
  - `bug-audit-2026-12-02/issues/09` (the switch-URL trust gate), from 17, now `wontfix`.
- `bug-audit-2026-12-02/issues/10` keeps the schema-version line of the spec. Issue 20 leaves it out.
- None of the `bug-audit-2026-12-02` tickets is covered by this work, so none of them changed status.
