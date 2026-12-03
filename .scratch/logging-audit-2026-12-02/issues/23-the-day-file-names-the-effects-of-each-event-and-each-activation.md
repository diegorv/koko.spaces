# 23: The day file names what koko asked for on each event, and which window each activation named

**Status:** resolved
**Blocked by:** none

**What to build:** Three parts:

1. **The effects line.** After each Engine event that produced effects, write `effects of <n>:` with the effect kinds and window keys. The `processed` line stays byte-identical.
2. **The level rule.** The `processed` line of an event with effects is kept: notice, not debug.
3. **The activation line.** Every `activated` event writes `activation <n> pid <p> window <k>`, at notice, with or without effects.

Source: MVP cut of the logging audit, Change 1 ([ranking](../work/mvp-ranking/ranking.md), section 3), built from:
- Issue 07: P1-08, plus P1-09 cut down to effects only;
- the activation payload: the first half of Issue 13's P1-10, and Issue 07's P2-23 for `activated`. Here it is at notice instead of `.debug`.

Decisions:
- **D4, recommended, open at triage:** new lines with no oracle prefix, and the `processed` line untouched.
- **D1, decided by the owner:** the bundle id goes in the private part (Issue 22).

## Problem and evidence

- **The per-event line is a count.** Today it is `#412 switchToNumber 3 queued 1 shown [..] -> [..] effects 4` and nothing else. It is built from `effects.count` in `Engine.process` (`Sources/KokoPlatform/Engine/Engine.swift:428-433`). The day files keep about 600-920 events a day that had effects, and none names a window ([ranking](../work/mvp-ranking/ranking.md) C24).
- **Effectful events are dropped.** `activated`, `parkLanded`, `pointer`, `launched` and quiet `observed` events are `.debug` unless `shown` changed (`Sources/KokoPlatform/Engine/EventLogLine.swift:55-59`), so the ones that moved windows never reach the file.
- **The payload is there but unused.** `.activated(pid:focusedWindow:)` carries the pid and the CoreGraphics window id (`Sources/KokoCore/Events/Event.swift:21`), and the core matches it to a tracked window by `binding.pid` and `binding.windowID` (`WorkspaceState+Activated.swift:36-38`). No line writes either. Today's file has 1,038 activation flip-backs it cannot explain.

Of the 15 real bugs replayed ([bug-replay](../work/mvp-ranking/bug-replay.md)), this Issue answers:
- **B1 Q2:** a failed `park of window 306` is matched by key to the `effects of <n>` line that listed `park 306`. `slow-app-moves/issues/01` could match only by timing.
- **B3:** what the relaunch restored and parked, and which app's activation caused `#20 activated … AW:2 -> AW:1 effects 5`.
- **B7:** the pid and window of the five effect-free activations in displays-01 step 4. `displays-01-step-4-focus/issues/01` says the log "does not name them, not even at debug".
- **B11:** which parked sibling koko focused.

It splits "the core never asked" from "the platform did not carry it out", which Issue 22's failure line completes.

Lines (category `events`, notice):

| Row | Line | When |
|---|---|---|
| P1-08 | `effects of <n>: restore 12 park 41,42 focus 12 activateKoko movePointer announce` | After every event with effects, with the `<n>` of its `processed` line. Kinds in the order of `Effect.swift` (`restore`, `park`, `focus`, `activateKoko`, `movePointer`, `announce`), empty kinds left out, window keys comma-separated, and more than 20 keys of one kind end in `+<k>` |
| P1-09 | the `processed` line, text unchanged | `EventLogLine.level(for:)` returns `.default` when the event had effects, as well as when `shown` or the displays changed. An event with no effects keeps today's level |
| P1-10 (first half) | `activation <n> pid <p> window <k>` | For every `activated` event. `<k>` is the key of the tracked window whose binding has that pid and window id; `untracked cg <id>` when no tracked window has them; `none` when the event names no window. Read from the state before the event. The bundle id is the private part |

None of the lines starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, so the e2e oracle reads them as `other` (`e2e/src/oracles/events.ts:36-41`). The oracle reads at debug level, so the level change is invisible to it.

## Acceptance criteria

- [x] **The `processed` line** is byte-identical for every event kind, in every case it has today. The `EventLogLineTests` strings stay as they are.
- [x] **The effects line:**
  - every event that produced effects is followed by one `effects of <n>:` line in the format above, with the same `<n>`;
  - an event with no effects writes none;
  - the `+<k>` cap holds past 20 keys of one kind.
- [x] **The level rule:** an `activated`, `parkLanded`, `pointer`, `launched` or `observed` event with effects logs its `processed` line at notice. One with no effects keeps today's level.
- [x] **The activation line:**
  - every `activated` event writes one `activation <n>` line at notice, with or without effects;
  - `<k>` is the tracked key, `untracked cg <id>` or `none`, as above.
- [x] **No oracle prefix:** no new line starts with an oracle prefix.
- [x] **Tests, written first and seen failing:**
  - `EventLogLine`: the `effects of` text (kind order, empty kinds, the `+<k>` cap), the level table for each event kind with and without effects, and the activation text for each of the three window cases;
  - one Engine wiring test through a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`). The dispatcher is built inside the Engine, so the test drives it through `FakeWindowSystem`, not a fake dispatcher;
  - `e2e/src/oracles/events.test.ts`: one fixture for each new line shape, parsed as `other`, and the `processed` fixtures parse as before.

E2E: quick

## Comments

- 2026-12-02: Filed from the MVP cut of the logging audit at 4d54cba0. `Sources/` has not changed since the audit's 1af3eea8. Not built and not reproduced live. The ranking estimates about 60-90 production lines and 150-200 test lines.
- 2026-12-02: Differences from Issue 07:
  - P1-09 drops the clause "or the window keys or workspace ids changed", because Issue 24 writes those facts as lines of their own;
  - the activation payload is at notice, not `.debug`, because it is what displays-01 step 4 lacked.
- 2026-12-02: Left out, and still in Issue 07:
  - P1-11 to P1-16, P1-64 to P1-71, and P2-20 to P2-23 apart from the activation payload, and P2-96;
  - P1-64 (`effects of <n> dropped: dispatcher stopped`) is about 8 lines and may be added at triage.
  - Issue 13's P1-10 branch reasons (`sibling`, `refused`, `brought into build`, …) stay in 13.
- 2026-12-02: Volume:
  - `effects of` adds about 600-900 lines a day;
  - the activation line was not measured; the estimate is 1-4k lines a day;
  - there is no cap within a day (Issue 02), and the busiest day so far is 330 KB against the 100 MB cap.
- 2026-12-02: Land this after Issue 22, so the activation line's bundle id reaches the file from the first day; that order is not required. It edits `Engine.process` near Issue 24's call site. The two are independent, and landing them in number order avoids a conflict.
- 2026-12-02: Multiple displays: neither line depends on a display. The activation line is meant to answer the displays-01 step 4 question, which comes from a two-display e2e run. Neither line was read on two displays.

- 2026-12-02, branch `issue/23-the-day-file-names-the-effects-of-each-event-and-each-activation`: docs(scratch): discovery for logging-audit Issue 23; feat: effects and activation line texts, and the effects level rule; feat: the Engine writes each event's effects and each activation's window; test(e2e): the effects and activation lines parse as other; docs(spec): the effects and activation lines and the effects level rule; style: format the effects and activation lines and their tests; docs(scratch): review for logging-audit Issue 23; fix: name the app on an activation of an untracked window of a tracked pid; docs(scratch): re-review round 2 for logging-audit Issue 23. Deliver: Review round 1 (claude): APPROVED, with 2 minor findings and 1 nit. I fixed both minor findings. - Finding 1 (minor) fixed: `Engine.process` now takes the activation line's private part (the bundle id) from the named tracked window. If that window is not tracked, it takes it from any window in `before` with the same pid. Before, an untracked window or no window from a pid koko tracks lost the bundle id. The wiring test in EngineDispatchTests now expects `com.apple.Terminal` on all three activation lines. It failed before the fix and passes after. - Finding 3 (minor) partly fixed: the wiring test now checks that the three lines around the last activation come in order: `processed`, then `effects of n:`, then `activation n pid 501 window <k>`. It does not check that the lookup reads `before` rather than `state`. In this scenario both give the same key, and only a contrived setup could tell them apart, for a default that no criterion names. This is written under "## Resolution" in work/23/review.md. - not fixed (nit): `Sources/KokoPlatform/Engine/Engine.swift:400-402`: the doc comment "and an activation the window it named" has lost a verb ("and, for an activation, the window it named"). Line 402 is also wrapped longer than its neighbours. These nits are not tracked further. Checks: EngineDispatchTests failed before the fix (1 issue) and passed after it (37/37). The typecheck and lint (`swift build --build-tests && scripts/lint.sh`) exited 0. Tests: exit=0 at 5f80e756 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/23-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/23/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/23/review-2.md, by claude). not fixed (nit): nit: docs/spec/persistence-and-recovery.md:248. "A tracked window's bundle id is the private part." is narrower than the code, which also uses the bundle id of another tracked window with the same pid. Fix: reword it to "the named tracked window's bundle id, or else that of any tracked window with that pid".; not fixed (nit): nit: Sources/KokoPlatform/Engine/Engine.swift:400-402 (carried over from round 1). The doc comment "and an activation the window it named" has lost a verb, and line 402 is also wrapped longer than its neighbours. Fix: "and, for an activation, the window it named", wrapped to match the lines around it.. These nits are not tracked further.
