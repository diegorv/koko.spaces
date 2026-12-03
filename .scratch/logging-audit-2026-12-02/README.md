# Logging audit 2026-12-02

A read-only audit of how koko persists its logs and which code paths log nothing, run because the owner wants enough logs to debug any bug after the fact. Each file under `Sources/` was read in full by one agent, in 25 slices. Separate reviews covered the log pipeline (`work/persistence.md`) and the consumers of the logs: the e2e oracle, the docs and past Issues (`work/consumers.md`). A synthesis opened 229 of the cited sites again, dropped 1 claim and corrected 9.

Nothing was built, run or reproduced live, apart from the unified-store and day-file counts in `work/persistence.md`. The findings and their file:line evidence are in [report.md](report.md). The slice notes are in [work/](work/).

The owner decided on 2026-12-02 to file the Issues below as `needs-triage`.

## Decisions

| # | Question | Answer |
|---|---|---|
| D1 | Does the private part reach the day file? | Yes, in a separate `private` field, printed only by `koko log --private` (Issue 21). Decided by the owner |
| D2 | A verbose switch or always-on tiers? | Two always-on tiers: `events-*.jsonl` and `debug-*.jsonl` (Issue 06). Decided by the owner |
| D3-D12 | Retention, e2e line shapes, bundle ids, core reasons, invariant check, the sink, CLI logging, test pollution, names in public text, `.info` | The report's recommendation (section 7), open at triage |

## Filed

| Issue | Outcome | Blocked by |
|---|---|---|
| [01](issues/01-record-identity-and-an-honest-reader.md) | `ready-for-agent`, cut at triage: every day-file record has a sequence number and a millisecond time, and `koko log` reports what it could not read | 22 |
| [02](issues/02-day-file-durability.md) | `ready-for-agent`, cut at triage: a quit waits, for at most 1 s, for the day-file writer | 01, 22 |
| [03](issues/03-keep-tests-out-of-kokos-unified-log.md) | `ready-for-agent`, cut at triage: a live run judges the events of koko's own process only | none |
| [04](issues/04-privacy-fixes-and-one-failure-helper.md) | No path, slot name, profile name or error text is logged public, and every error line shows type, domain and code | none |
| [05](issues/05-route-every-logger-through-eventlog.md) | Every log call goes through EventLog, so effect failures and the lifecycle, trust, settings and socket lines reach the day file | 01, 04 |
| [06](issues/06-debug-tier.md) | The `.info` and `.debug` lines of every category reach an always-on debug tier that `koko log --debug` merges with the events tier | 01, 02 |
| [07](issues/07-effects-line-dispatcher-outcomes-level-rule.md) | `ready-for-agent`, cut at triage: an event whose effects the stopped dispatcher dropped says so in the day file | none |
| [08](issues/08-engine-state-diffs.md) | The Engine writes what an event changed in membership, profiles, rules, displays and focus, by comparing the state before and after | 03 |
| [09](issues/09-invariant-check-in-production.md) | `ready-for-agent`, cut at triage: a broken state invariant is written once as a fault, naming the event that broke it | none |
| [10](issues/10-decision-notes-and-command-refusal-reasons.md) | A refused or no-op command, and a refused switch or focus inside the core, says why in the log | 03 |
| [11](issues/11-core-refusal-notes-for-user-actions.md) | A refused or chosen user action in the core writes a note line with a closed reason | 10 |
| [12](issues/12-launch-relaunch-quit-and-trust-decisions.md) | A launch, a relaunch, a quit and every trust change leave a line in the day file | 05, 10 |
| [13](issues/13-observation-fill-and-display-change-decisions.md) | What the core decides about a window or a display change writes a note line | 06, 10 |
| [14](issues/14-settings-state-json-and-the-variant-mirror.md) | Loading, saving and dropping settings, state.json and variant-mirror data leaves a line in the day file | 04, 05, 10 |
| [15](issues/15-accessibility-and-window-system-failure-lines.md) | Accessibility, window-list and display failures name their step, attribute, pid and error code in the day file | 05, 06 |
| [16](issues/16-socket-server-and-cli-lines.md) | Every failure of the command socket and every `koko` CLI outcome is written to the day file | 01, 05 |
| [17](issues/17-app-shell-lines.md) | Every alert, prompt and panel path in the app shell writes a line saying what it did, and events say where they came from | 05 |
| [18](issues/18-hotkeys-mouse-tap-pointer-and-drag-outcomes.md) | Hotkey registration, mouse-tap failures, pointer grabs and every drag drop are written with their outcome | 05, 10 |
| [19](issues/19-overlay-hud-snapshot-probes-and-service-lifecycle.md) | The overlay, focus border, HUD, bar snapshot, debug probes and every service write why they hid, failed, started or stopped | 05, 06 |
| [20](issues/20-docs-and-specs.md) | The spec, SW-28, the CLI docs, the skill and the glossary describe the log the code writes | 01, 02, 06, 22 |
| [21](issues/21-the-day-files-keep-the-private-part.md) | `wontfix`, replaced by 22 | 01 |
| [22](issues/22-the-day-file-keeps-error-lines-private-parts-and-the-build.md) | MVP cut, Change 2: the Engine and root loggers reach the day file, the private part is kept, and each run starts with a launch record | none |
| [23](issues/23-the-day-file-names-the-effects-of-each-event-and-each-activation.md) | MVP cut, Change 1: each event with effects names them, and each activation names its pid and window | none |
| [24](issues/24-the-engine-writes-what-each-event-changed.md) | MVP cut, Change 3: the Engine writes what each event changed: windows, zone placements, workspace numbers, places, focus display, display changes, restore bursts and app answers | none |
| [25](issues/25-the-engine-writes-what-each-drag-did.md) | Added to the MVP by the owner: each drag says move or resize and where the drop ended | none |
| [26](issues/26-the-engine-writes-the-window-stacking-order.md) | Added to the MVP by the owner: the front-to-back order of the windows on each display, when it changes | none |
| [27](issues/27-the-day-file-keeps-variants-arrangements-profiles-and-what-the-json-files-hold.md) | Added by the owner after the MVP: changes to workspaces, variants, saved arrangements, profiles and the desk view, and what state.json and settings.json load, write and skip | none |

## MVP cut

On 2026-12-02 nine reviewers checked the 21 Issues against the code and against 15 real past bugs. A tenth agent then ranked a minimal first cut without the earlier session's view. Its verdict and the reviewers' notes are in [work/mvp-ranking/](work/mvp-ranking/ranking.md). It proposes three changes, filed as 22, 23 and 24. The owner then added display changes, zone placements and workspace numbers to 24, and filed 25 (drags) and 26 (stacking order). They land in number order. The owner then triaged 01 and 02, cut as the reviewers proposed, to run after 26. On 2026-12-03 the owner triaged 03, 07 and 09 the same way: 03 to the oracle's process term, 07 to P1-64, 09 to the minimal check. Section 8 of the ranking lists what to cut or correct in each of the other Issues.

## Other Issues

- Replaced: `e2e-events-source/issues/01` is `wontfix`. Its evidence, criteria and `E2E: zones-01` line moved to Issue 03.
- Replaced: Issue 21 is `wontfix`. Its criteria moved whole to Issue 22.
- Kept open, linked from the Issue that only logs around them:
  - `late-first-window/issues/01` (the AX registration retry), from 15;
  - `slow-app-moves/issues/01`, from 05 and 07;
  - `bug-audit-2026-12-01/issues/05` (the settings write that drops data), from 14;
  - `bug-audit-2026-12-02/issues/08` (CLI connect errors), from 16;
  - `bug-audit-2026-12-02/issues/09` (the switch-URL trust gate), from 17.
- `bug-audit-2026-12-02/issues/10` keeps the schema-version line of the spec. Issue 20 leaves it out.
- None of the `bug-audit-2026-12-02` tickets is covered by this work, so none of them changed status.
