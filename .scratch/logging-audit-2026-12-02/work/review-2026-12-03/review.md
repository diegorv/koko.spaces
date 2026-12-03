# Review of the remaining logging-audit Issues, 2026-12-03

The owner asked to review the 15 Issues still open after 22-27, 01, 02, 03, 07 and 09, and to say which still make sense.

## How it ran

- **Agents:** a workflow of 20 agents, run read-only on main at b5214e59. Issue 27 was being built on its branch at the time, and its scope was treated as landing.
- **Groups:** the Issues were split into 10 groups: 04+05, 06, 08+12, 10+11, 13, 14+16, 15, 17+18, 19 and 20.
- **Per group:**
  - a Sonnet reviewer read the Issue, its report rows, the MVP ranking and validation notes, and the code at HEAD. It gave each row a status (done elsewhere, still needed, wrong, low value, obsolete), and the Issue a verdict and a priority.
  - an Opus verifier then tried to refute the review: it checked every "done elsewhere" claim in the code, and looked for rows and facts the reviewer missed.
- **Results:** the verifier's verdict is the final one. The raw output of all 20 agents is in [results.json](results.json).

Nothing was built, run or reproduced live. Line estimates are the agents'.

## Outcome, applied on 2026-12-03 on the owner's choice

| Issue | Verdict | Where its work went |
|---|---|---|
| 04 | `wontfix`, merged | The mirror problem line and the day file's own error went to 29. The SW-28 clause went to 20. |
| 05 | `wontfix` | Issue 22 routed every logger that matters; four bare loggers are left, on rare paths. |
| 06 | `wontfix` | Withdraws D2. It answers none of the 15 bugs, and would cost about 500 lines. |
| 08 | `wontfix` | 24 and 27 cover it. P2-81 went to 12. |
| 10 | `wontfix`, merged | Two switch cases went to 11, and the `DecisionNotes` contract to 30. |
| 11 | cut, `ready-for-agent` | One switch line, plus why a send or zone hotkey did nothing. |
| 12 | cut, `ready-for-agent`, after 28 | The launch line (resumed or fresh, boot, previous run, counts), each saved window's fate, and the quit-timeout keys. |
| 13 | cut, `ready-for-agent` | Part A: why a window is unmanaged (B2), and a CoreGraphics id change. Part B went to 30. |
| 14 | `wontfix`, merged | P2-93 and P1-41 went to 29. 27 took the rest. |
| 15 | cut, `ready-for-agent` | Where a move or focus failed, AX registration failures, and dropped-window counts. |
| 16 | `wontfix` | Issue 22 logs the server's failures. The CLI side waits on `bug-audit-2026-12-02` Issue 08. |
| 17 | `wontfix` | Rare dead ends that show on screen. The origin line would mislabel the Settings button. |
| 18 | cut, `ready-for-agent` | The tap's re-enable, hotkey recording, the refused combination's modifiers, and the zone a drop highlighted. |
| 19 | `wontfix`, merged | `native tiling on/off` went to 29. Issue 26's stacking line answers B13. |
| 20 | cut, `ready-for-agent` | A docs pass: the process term, SW-28's exceptions, a multi-display bullet, and small nits. |
| 28 | new, `ready-for-agent` | Two misleading Issue 24 lines: `gone -> forgotten` for a place filled in the same event, and `expired` for every place that ended. |
| 29 | new, `ready-for-agent` | The small fixes left from 04, 14 and 19. |
| 30 | new, `needs-triage` | Issue 13's Part B: why a window did not fill its place. It also holds the open owner decision on the timed burst close. |

## Where the reviewer and the verifier disagreed

- **14:** the reviewer said `wontfix`. The verifier kept P2-93: the 8 pt size gate behind B4 and the burst start added for B5 are set only by hand, so the day file cannot tell a tuned value from the default.
- **17:** the reviewer kept an origin line. The verifier showed it would label the Settings window's New Workspace button as a menu click, and would not have helped B15.
- **13:** the reviewer put it at "when a bug asks". The verifier moved P1-129 to "now", because B2 is open and can only be answered by a line written before it happens again.

Confidence was medium for 11, 12, 13, 14 and 18, and high for the rest.

## Found by the review, not filed

- **Focused window changes are not written.** An observation can change `focusedWindow` through `takeFrontmostFocus` (`WorkspaceState+Observed.swift:830-838`), and no line records it. Issue 24 compares only `focusedDisplay`, and Issue 23's activation line covers `activated` events only. The focused window drives the focus border, the send refusal "no keyboard window" and a switch's keyboard target. A `focus window <a> -> <b> by <kind>` line next to `focus display` would take about 4 lines. Found by the Issue 19 verifier.
- **Crash durability.** The day-file writer is asynchronous, Issue 02 flushes only at quit, and koko has no uncaught-exception or signal handler. The lines just before a crash can be lost. No log line can fix this.
- **The focus border's style is not in the file at launch.** By default there is no border colour, and Issue 27's `settings.json loaded` line lists no border fields.
- **A free window moved by something outside koko.** P1-125's adopted-move half could be written by the Engine alone, as `window <k> ws <w> free placement followed a move`. Its volume is unmeasured.
- **Apps not answering at launch.** Issue 24's not-answering transition runs only for `.observed` events, so an app that does not answer at launch gets no line from the launch itself.
- **A lint fence against bare `Logger`s.** It is cheap, but no bug has needed it.
