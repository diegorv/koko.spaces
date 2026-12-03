# 24: The Engine writes what each event changed: windows joining, going and moving, zone placements, workspace numbers, places, the focused display, display changes, restore bursts and apps that stop answering

**Status:** resolved
**Blocked by:** none

**What to build:**
- **The diff.** One pure function in KokoPlatform takes the state before and after an event, the event and its index, and returns the lines of the table below. `Engine.process` calls it and writes each line to `events` at notice.
- **The transitions.** The Engine keeps a small transition state of its own, so that the observation and app-answer lines are written once per transition and not on every observation.
- **No core change.**

Source: MVP cut of the logging audit, Change 3 ([ranking](../work/mvp-ranking/ranking.md), section 3), built from:
- Issue 08: P1-119, P1-121, P1-127, P1-137 corrected, P1-152, and a membership move that 08 lacks;
- Issue 08's display rows: P1-130, P1-153, P2-72, and P1-139's profile change without its outcome enum. The ranking left them out; the owner asked for them on 2026-12-02;
- Issue 08's P1-53, workspace numbers after a reorder, renumber or delete, and a zone placement line. The owner asked for both on 2026-12-02;
- Issue 13: P2-68, P1-118, P1-124, the Engine side only;
- Issue 15: P1-74, the Engine side only.

Decisions:
- **D4, recommended, open at triage:** new lines with no oracle prefix.
- **D6, recommended, open at triage:** Engine diffs first.
- **D1, decided by the owner:** bundle ids and names go in the private part (Issue 22).

## Problem and evidence

- **Changes are invisible.** These changes happen inside `state.handle` and leave only `effects <k>` in the day file. `Engine.process` already holds `before` and `state` (`Sources/KokoPlatform/Engine/Engine.swift:414-433`).
- **The cost is small.** `persist` already copies the persisted part of the state and compares it with `==` on every event (`RuntimeStateChange.swift`, [ranking](../work/mvp-ranking/ranking.md) C16). A diff of a few dictionaries costs less.

Of the 15 real bugs replayed ([bug-replay](../work/mvp-ranking/bug-replay.md)), this Issue answers:
- **B6:** `focus display MB -> AW by pointer` at the event before the pill switch.
- **B7:** `focus display AW -> MB by activated`, together with Issue 23's activation line.
- **B5, only when the process ended:** `burst pid … closed` at t1, then `window <k> joined ws 2` at t2 > t1. A burst that closes by time while its process keeps running writes no `closed` line here: the Engine reads only `restoreBursts.startedAt`, and the open test (`isRestoreBurstOpen`) is internal to the core, which this Issue does not change. That close is a core outcome and stays in Issue 13 (P2-68, `burst pid <p> closed`). Taken at the fix step of the build; the owner confirms or overrules it.
- **B1 Q3:** Unity was not answering from t1 to t2.

It answers in part:
- **B4:** place `m` stayed waiting while Chrome's window joined ws 1. The cause, a size gate inside the reducer (`WorkspaceState+Fill.swift:246-266`), stays invisible.
- **B2:** the app was answering and no join line followed. That narrows the cause to the observer registration or eligibility, which are not logged.

More generally, it covers the class "my window is on the wrong workspace" and "it vanished from 3".

**Display changes.** The `processed` line of a display change already says `displays changed` and which workspace each display shows. Nothing says:
- why a display got that workspace: its returning workspace, its previous one, a gone display's workspace, a new one, or another hidden one;
- which workspace became returning when a display went;
- whether each workspace reused an arrangement for the new configuration or seeded one;
- which profile became active.

The core decides all of it in `adoptDisplays` and `assignWorkspacesToDisplays` (`Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:51-182`, `WorkspaceState+DisplayAssignment.swift:25-66`), and the result can be read from the desk and the arrangements before and after.

Where the call goes, verified in the code:
- **After the renumber re-handle.** A reorder, renumber or delete handles `ruleSettingsEvent` and `profilesEvent` again after the `processed` line (`Engine.swift:466-476`), so the call goes after that block.
- **Before the `quit` branch** (`:478`), so the quit's changes are written.
- **Skipped events:** only `pointer .dragged` and `pointer .shiftChanged`.
- **Mouse-down is compared.** A mouse-down sets `focusedDisplay` (`Sources/KokoCore/Workspace/WorkspaceState+Pointer.swift:13-16`), so skipping every pointer event except `up`, as Issue 08 says, would mean `focus display … by` a click never fires.

Lines (category `events`, notice; every line carries the event index `<n>`, as the `processed` line does):

| Row | Line | Read from |
|---|---|---|
| P1-119 | `<n> window <k> joined ws <id> member <m> display <d> pid <p> cg <wid>`; bundle id private | a window key in the state after the event and not before |
| P1-121 | `<n> window <k> gone -> place <m> ws <id> waiting` or `provisional`; `<n> window <k> gone -> forgotten` | a key in the state before and not after, and the waiting places after |
| new | `<n> window <k> ws <a> -> <b>` | a key kept by the event whose workspace changed: a send, a give-back, a delete into another workspace |
| P1-127 | `<n> window <k> left alone`, `<n> window <k> back` | the window's left-alone flag before and after |
| new | `<n> window <k> ws <id> zone <a> -> <b>`, where `<a>` and `<b>` are a zone id or `free` | each member's placement in its workspace's arrangement for the current configuration (`Placement.zone` or `.free`, `Sources/KokoCore/Workspace/Placement.swift`), before and after. Only a change of kind or zone is written, never a free window's new frame. Not compared when the configuration changed: the display-change lines cover that. An accordion zone keeps its windows in ascending key order (GLOSSARY, Accordion zone), so the members placed in a zone give its stack order |
| P1-53 | `<n> ws <id> number <a> -> <b>`, one per workspace whose number changed; `<n> app rules <x> -> <y>` when the rules changed; `<n> preferred displays changed` when they did; names private | `workspaces[].number`, `appRules` and `preferredSlots` before and after. Read after the re-handle, so the rules and preferences the renumber moved are included |
| P1-137 | `<n> focus display <a> -> <b> by <event kind>` | `focusedDisplay` before and after, mouse-down included |
| P1-152 | `<n> place <m> settled ws <id>`, `<n> place <m> expired ws <id>`, `<n> place <m> filled by window <k> ws <id>` | the waiting places before and after |
| P2-68 | `<n> burst pid <p> started`, `excluded`, `closed` | `restoreBursts.startedAt` keys and `none` before and after (`Sources/KokoCore/Workspace/RestoreBursts.swift`, fields `package`) |
| P1-118 | `<n> observation ignored: <locked/no displays/no main display>`, and `<n> observation handled again` when it ends | the observation's `isSessionLocked`, an empty `displays`, no main display after; once on entering a reason, once on leaving |
| P1-124 | `<n> observation deferred: <mouse down/displays unsettled/reassert pending>`, and `<n> observation no longer deferred` | the observation's `isLeftMouseDown`, `!before.hasSameDisplays(as:)`, `before.isDeskReassertPending` (the same tests as `WorkspaceState+Handle.swift:73-79`); once per stretch |
| P1-74 | `<n> app pid <p> not answering`, `<n> app pid <p> answering again`; bundle id private | each app's `answer` in `observation.apps` (`AppAnswer.notAnswering`); once per transition |
| P1-130 | `<n> display change: displays <a> -> <b> configuration <old> -> <new> arrangement reused ws <ids> seeded ws <ids>`; the combination (slot names) private | the displays and `currentConfiguration` before and after. A workspace's active variant `reused` when it held an arrangement for the new configuration before, `seeded` when it held one only for the outgoing configuration (`WorkspaceState+DisplayChange.swift:139-180`) |
| P1-130 | `<n> desk reassert pending`, `<n> desk reassert done` | `isDeskReassertPending` before and after |
| P2-72 | `<n> display gone <d>: ws <id> returning`, followed by `held by display <d2>` when another display took it | the keys new in `desk.returning`, and `desk.held` after (`WorkspaceState+DisplayChange.swift:63-76`) |
| P1-153 | `<n> display <d> shows ws <id> via <returning/previous/held from <d2>/new/hidden>` | each display whose shown workspace changed in an event that changed the displays. The via is: `returning` when the workspace is `before.desk.returning[d]`; `previous` when it is `before.desk.previous[d]`; `held from <d2>` when gone display d2 showed it before; `new` when it did not exist before; `hidden` otherwise. `hidden` covers a preferred slot, an empty filler and a saved arrangement, which the diff cannot tell apart (`WorkspaceState+DisplayAssignment.swift:25-66`) |
| P1-139 (part) | `<n> profile <i> -> <j>`, indexes into `displayProfiles`, `none` for no profile; names private | `activeProfile` before and after. Whether no profile matched or several did needs a core outcome, which stays in Issue 08 |

Rules:
- **`launched`:** no per-window lines. The launch goes from an empty state to the desk, so a diff would call every restored window a join. Issue 23's `effects of` line already lists what the launch restored.
- **No reason for `not answering`.** `AppAnswer.notAnswering` carries none, and a cancelled scan never reaches the Engine (`Engine+Observing.swift:75-80`), so the line cannot misreport a cancel. Issue 15 keeps the AX-side reasons.
- **No oracle prefix.** No line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`. The `processed` line is untouched.

## Acceptance criteria

- [x] **Change lines:**
  - each change in the table writes its line once, for the event that made it, with that event's `<n>`;
  - an event that changes none of them writes none of them.
- [x] **Placement:**
  - a reorder that renumbers writes its lines once, after the re-handle;
  - a `quit` event writes its lines before the quit branch returns.
- [x] **Mouse-down:** it writes `focus display <a> -> <b> by pointer` when it moves the focused display.
- [x] **`launched`** writes no `joined` line.
- [x] **Transitions:**
  - an app that stays not answering over several observations writes one `not answering` line, then one `answering again`;
  - a stretch of ignored or deferred observations writes one line on entering and one on leaving.
- [x] **Zones:** moving a window into a zone, out to free, or into another zone writes one `zone <a> -> <b>` line. A free window moved within its display writes none.
- [x] **Workspace numbers:** ⌃⌥⌘→ that exchanges two numbers writes one `number` line per workspace, and the `app rules` and `preferred displays` lines when they moved.
- [x] **Display changes:**
  - an unplug writes one `display change`, one `display gone` per gone display, and one `display <d> shows … via` per display whose workspace changed;
  - a replug writes the same with `via returning` for the display that got its workspace back;
  - a profile change writes one `profile` line.
- [ ] **The unplug and replug by hand:** after [manual check 1](../../../docs/manual-checks.md#1-unplug-and-replug-the-aw2724hf), `koko log` shows those lines for both the unplug and the replug, and their workspaces match the snapshots the check takes.
- [x] **Privacy:** ids, keys, pids and indexes are public. Bundle ids, workspace and profile names and the combination are only in the private part.
- [x] **Tests, written first and seen failing:**
  - pure tests of the diff function on constructed before/after states, one per row, and one per `via` case of P1-153;
  - Engine wiring tests through a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`): the placement after the renumber, the mouse-down focus change, and no line for an event that changes nothing;
  - `e2e/src/oracles/events.test.ts`: a fixture for each new line shape, parsed as `other`.

E2E: quick, displays-01

## Comments

- 2026-12-02: Filed from the MVP cut of the logging audit at 4d54cba0. `Sources/` has not changed since the audit's 1af3eea8. Not built and not reproduced live. The ranking estimates about 130-180 production lines and 250-300 test lines in 3-4 files, without the display rows. The display, zone and workspace-number rows are my estimate, not the ranking's: about 60-100 more production lines and 150 more test lines.
- 2026-12-02: Corrections to Issue 08, verified in the code:
  - its pointer rule would hide every click that moves the focused display;
  - the diff must run after the renumber re-handle;
  - its lines lacked the event index;
  - it had no line for a window that changes workspace.
- 2026-12-02: Left out, and still in their Issues:
  - **08:** P1-51 and P1-52 (profile and saved-arrangement edits); P1-53's dropped-rule count and swap-partner text beyond the lines above; P1-139's outcome enum (no profile matched, or several did), which needs a core change; P2-59 and P2-60; and P2-81, which repeats P1-121.
  - **13:** every `via`, `not tracked`, fill-gate and eligibility reason, and P1-10's branch reasons.
  - **15:** every row inside the AX layer.
- 2026-12-02: Volume: estimated below about 1k lines a day, mostly joins and closes, plus one deferred pair per drag. The display lines come only with a display change. Not measured.
- 2026-12-02: Land after Issue 23. Both edit `Engine.process` and share the `<n>` convention. Issue 22 first gives the bundle ids a private field from the first day; neither order is required.
- 2026-12-02: Multiple displays:
  - **Lines concerned:** the display rows, the `focus display` line, the `display <d>` field of the join line, and the `no displays`/`no main display` reasons.
  - **Not read on two displays:** none of these lines has been.
  - **`displays-01`** runs on two screens but unplugs nothing. Its sign-off run will be the first two-display trace of the focus and join lines.
  - **The unplug and replug lines** are checked only by manual check 1, because no e2e scenario unplugs a display (`displays-02` is not written).

  Line shape: every line starts with `<n> `, never `#`, so the oracle's anchored patterns (`e2e/src/oracles/events.ts:37-41`) read it as `other`.

- 2026-12-02, branch `issue/24-the-engine-writes-what-each-event-changed`: docs(scratch): discovery for logging-audit Issue 24; feat: the lines of what an event changed, read from the state before and after; feat: the Engine writes what each event changed, after a renumber's re-handle; test(e2e): the lines of what an event changed parse as other; docs(spec): the lines of what each event changed; style: format the change lines and their tests; docs(scratch): review for logging-audit Issue 24; test: the reorder's change lines test fails when the lines are written before the re-handle; docs: a burst closed by time is not written by the Engine, Issue 13 owns it; docs(scratch): resolution of the review of Issue 24; docs(scratch): re-review of Issue 24, round 2; docs(scratch): Issue 13 owns the timed close of P2-68. Deliver: Review round 1 (review.md, claude): CHANGES_REQUESTED, then a fix round ran. Review round 2 (review-2.md, claude): APPROVED with one minor finding, fixed here. Fixed: minor finding 1 (Issue 13 tracking gap for P2-68). Issue 13 now has a dated comment (.scratch/logging-audit-2026-12-02/issues/13-observation-fill-and-display-change-decisions.md) saying the timed close of P2-68 comes back to Issue 13 as a core note. That is a burst that closes by time while its process keeps running. The comment also says Issue 24 writes `closed` only when the process ended, and that the owner confirms or overrules this. It is written now, before the owner's answer, so the close cannot be dropped from both Issues in the meantime. The resolution is recorded in work/24/review-2.md. Checks: this round changed only .scratch tracking files, so no tests or typecheck were re-run. relay after-review printed [] (exit 0). Tests: exit=0 at 4ceca784 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/24-deliver.log). Reviews: round 1: CHANGES_REQUESTED (.scratch/logging-audit-2026-12-02/work/24/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/24/review-2.md, by claude).
