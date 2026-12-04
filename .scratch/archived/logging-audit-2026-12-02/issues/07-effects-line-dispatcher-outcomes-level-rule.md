# 07: An event whose effects the stopped dispatcher dropped says so in the day file

**Status:** resolved
**Blocked by:** none

**What to build:**
- **The line.** When an event produced effects while the effect dispatcher is not running, the Engine writes `effects of <n> dropped: dispatcher stopped (<k>)` in category `events`, at notice. `<n>` is the event's index, the same as on its `processed` and `effects of <n>:` lines, and `<k>` is the number of effects dropped.
- **Where.** In `Engine.process`, at the point where the effects go to the dispatcher: the quit branch, the `dispatchReparks` call of an observation and the `dispatch` call of every other event. The Engine reads whether the dispatcher runs; the dispatcher's API takes no event index.
- **No core change.** The dispatcher still drops the batch, as it does today.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 07, row P1-64). Cut at triage on 2026-12-03 to P1-64 alone, after the MVP review ([validate-07-08](../work/mvp-ranking/validate-07-08.md); [ranking](../work/mvp-ranking/ranking.md), sections 3 and 9). The effects line, the level rule and the activation payload were Issue 23's.
Decisions: D4, recommended and taken at triage: a new line with no oracle prefix.

## Problem and evidence

- **The batch is dropped without a word.** `EffectDispatcher.dispatch` and `dispatchReparks` return at once when the dispatcher is not running (`Sources/KokoPlatform/Engine/EffectDispatcher.swift:102-103, 120-121`). `isRunning` is private (`:45`).
- **When the dispatcher is not running.** The dispatcher is one of the Engine's services (`Engine.swift:258-261`). Services start when Accessibility is granted and stop when it is revoked (`Engine+Trust.swift:17-18, 25-26`). So it is stopped before the first grant at launch and after every revocation, for example after a rebuild that macOS no longer trusts.
- **What reaches the file today.** Since Issue 23, the file has the `processed` line and `effects of <n>: park 41,42 …`, which say what the core asked for. Nothing says that none of it was carried out. A reader sees `#412 switchToNumber 3 … effects 4`, then the `effects of` line, and nothing moved.
- **The quit batch too.** A quit while untrusted dispatches its restores into a stopped dispatcher (`Engine.swift:527-533`), so the parked windows stay off screen and the file has no line saying why. Issue 02's flush keeps lines written before the quit.
- **Sources of events while stopped.** The triggers, hotkeys and pointer are services (`Sources/KokoSpaces/KokoSpacesApp.swift:64`) and stop with the dispatcher. The command socket is not a service and keeps answering (`LiveCommandSocketServer.swift:4-6`), so `koko` commands still reach the Engine, and `launched` arrives before the first grant.

Line (category `events`, notice):

`effects of <n> dropped: dispatcher stopped (<k>)`

It does not start with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, so the e2e oracle reads it as `other` (`e2e/src/oracles/events.ts:36-41`). Volume: zero while trusted; one line per effectful command while untrusted.

Multiple displays: the line does not depend on displays.

## Acceptance criteria

- [x] **Dropped:** an event that produced effects while the dispatcher is not running writes one `effects of <n> dropped: dispatcher stopped (<k>)` line at notice, after its `effects of <n>:` line, with the same `<n>` and `<k>` equal to its number of effects. This holds for a command, an observation and a quit.
- [x] **Not dropped:** while the dispatcher runs, no such line is written. An event with no effects writes none, running or not.
- [x] **No oracle prefix:** the line starts with none of the oracle's prefixes.
- [x] **Tests, written first and seen failing:**
  - the line's text, as a pure function in `EventLogLine`;
  - an Engine wiring test through a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`) with `FakeWindowSystem`: an Engine with Accessibility never granted handles a command with effects and writes the line after its `effects of <n>:` line; the same command on a trusted Engine writes none;
  - `e2e/src/oracles/events.test.ts`: a fixture for the line, parsed as `other`.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: `slow-app-moves` Issue 01 edits the dispatcher's failure path. This Issue does not touch it.
- 2026-12-02: Moved to Issue 23, the MVP cut: P1-08, P1-09 cut to effects only, and P2-23's `activated` payload at notice.
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut to P1-64 as the MVP review proposed. The ranking puts the rest under "not now": rare, or needing per-effect lines that cost more than they return. Cut, and kept in the report (section 8, Issue 07) if a bug asks for one: P1-11 to P1-16, P1-65, P1-66, P1-68, P1-69, P1-71, P2-20 to P2-22 and P2-96. Two corrections from the review stay recorded for whoever picks them up: P1-16's "every event except the four machine events" is wrong (`launched`, `setAccordionPadding`, `setWaitingPlaceSettings` and `setPointerFollowsDisplay` are accepted before launch), and P1-12's reason cannot be read reliably from the state before and after.
- 2026-12-03: The block on 03 is soft (the line parses as `other`, and the oracle reads no level) and was dropped. Land after 03 and before 09, in number order: 09 also adds a line in `Engine.process`.
- 2026-12-03: No `E2E:` line: the e2e runs are trusted, so no scenario reaches the line.

- 2026-12-03, branch `issue/07-effects-line-dispatcher-outcomes-level-rule`: docs(scratch): discovery for the dropped-effects line; feat: the text of the dropped-effects line; feat: the Engine writes the effects a stopped dispatcher drops; test(e2e): the dropped-effects line parses as other; docs(spec): the dropped-effects line; style: wrap the dropped-effects tests to the line limit; docs(scratch): review of the dropped-effects line; docs: an observation's dropped count covers all its effects. Deliver: shipped without a re-review: docs/spec/persistence-and-recovery.md. Review round 1 (claude): APPROVED, with 1 nit. Fixed the nit: at docs/spec/persistence-and-recovery.md:248 the bullet said "an observation's re-parks". It now says "an observation's effects (its re-parks among them)", because an observation's dropped count covers all its effects. The fix is recorded under "## Resolution" in .scratch/logging-audit-2026-12-02/work/07/review.md. Checks: no Swift or e2e test needed to run for a docs-only change. A grep found no test that asserts the old wording. relay after-review listed only this docs file. Tests: exit=0 at d47c94d9 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/07-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/07/review.md, by claude).
- 2026-12-03: P2-23's variant and view part (count, active variant and desk view before and after) moved to Issue 27, as diff lines.
