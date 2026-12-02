# 07: The day file names the effects of each event, what the dispatcher dropped, and keeps effectful activations and drops

**Status:** needs-triage
**Blocked by:** 03

**What to build:** After each Engine event that produced effects, write a second line, `effects of <n>:`, listing the effect kinds and window keys, and leave the `processed` line byte-identical. Make the dispatcher report what it did not carry out for that event: batches dropped while stopped, pending moves and focus replaced, a pointer warp that failed, a park whose landing was not read. Raise `activated`, `parkLanded`, `pointer` and quiet `observed` events to `.notice` when they had effects or changed windows or workspaces, so they are kept.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 07)
Decisions: D2 decided by the owner (the `.debug` lines go to the debug tier, Issue 06); D4 recommended, open at triage (new prefix-free lines, the `processed` line untouched; the existing `announce` and `dropped park` texts stay)

## Problem and evidence

Today a bug report that says "the window stayed" meets `#412 switchToNumber 3 queued 1 shown [..] -> [..] effects 4` and nothing else. The line is built after `state.handle` at `Sources/KokoPlatform/Engine/Engine.swift:427-433` and counts effects; no line anywhere names a park, restore or focus. The dispatcher writes only dropped re-parks and pointer moves (`Sources/KokoPlatform/Engine/EffectDispatcher.swift:131, 135, 228, 232`).

`.scratch/slow-app-moves/issues/01-a-park-or-restore-the-app-does-not-answer.md` could match each failed park to an event by timing only ("no id links an effect to its event"). The `effects of <n>:` line gives that link: a failure line that names `park of window 306` is matched to the `effects of <n>:` line that lists `park 306`. That Issue stays open; this one only supplies the line.

The new lines must not start with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, and must not touch the `processed` line, whose oracle regex ends at `effects (\d+)$` (`e2e/src/oracles/events.ts:36-41`, section 6.3). The oracle gives any other line the type `other`.

Gaps in scope, with the proposed line (category `events`, level `.notice` unless the row says otherwise; every line below reaches the day file unless it says `debug`):

| Row | Where | Silent today | Proposed line |
|---|---|---|---|
| P1-08 | `Engine.swift:427-433` | which windows were restored, parked or focused | `effects of <n>: restore 12 park 41,42 focus 12 activateKoko movePointer announce`, written for each event with effects, at the level of its `processed` line. Kinds in the order of `Effect.swift`, empty kinds left out, window keys comma-separated, more than 20 keys of one kind end in `+<k>`. Per event with effects |
| P1-09 | `EventLogLine.swift:55-73` | `activated`, `parkLanded`, `pointer` and quiet `observed` are `.debug` unless `shown` changed, so effectful ones never persist | `processed` keeps its text; its level is `.notice` when the event had effects or the set of window keys or workspace ids changed. A no-op pointer event stays `.debug`. The comparison is not made for `pointer` events other than `up`. About +hundreds a day |
| P1-11 | `Engine.swift:418-419, 570-578` | an activation read before koko's park landed becomes `[]` | `activation <n> ignored: read before park of window <k>`. Rare |
| P1-12 | `Engine.swift:409`; `WorkspaceState+Handle.swift:80-94` | `_ = state.handle(landed)`: no line, three silent exits | `park landed window <k> <accepted/not a park point/untracked/no main display>`; `accepted` is `.debug`, the others `.notice`; the point is private. The Engine reads the reason from the window before and after, so no core change. Per park |
| P1-13 | `Engine.swift:416-420`; `EffectDispatcher.swift:166-172` | a drag's free placement discards the window's pending move | `drop <n> window <k> pending move discarded`, written when the dispatcher had a move to discard. Per drop |
| P1-14 | `Engine.swift:260-268, 309-313` | `send` after `finish()` ignores `enqueue` returning false | `event dropped after shutdown: <kind>`, `.error` for events a person sent; `.debug` for `observed`, `activated` and `pointer`, which keep arriving while services stop. `EventLogLine.kind` is private and is exposed for it. Rare |
| P1-15 | `Engine.swift:345-356, 404-514` | no time per event | `slow <n> <kind> took <ms> ms` when the step took over 50 ms; for every other event a `.debug` line `step <n> <kind> took <ms> ms`. The step is `process`, the persist wait included. Rare / debug per event |
| P1-16 | `WorkspaceState+Handle.swift:27-31` | events before launch return `[]` and read as `effects 0` | `event <n> dropped: not launched`, for every event except `observed`, `activated`, `pointer` and `parkLanded`. The Engine tests `state.isLaunched` before `handle`. Rare |
| P1-64 | `EffectDispatcher.swift:99-102, 116-118` | whole batches dropped while the dispatcher is not running, the `quit` batch included | `effects of <n> dropped: dispatcher stopped (<k>)`. Per effectful event while untrusted |
| P1-65 | `EffectDispatcher.swift:88-95` | `stop()` drops pending effects and cancels the drains | `dispatcher stopped: dropped <k> pending on <l> lanes`. Rare |
| P1-66 | `EffectDispatcher.swift:175-179, 212-216` | a newer effect replaces a window's pending move; keyboard effects drop older focus | `effects of <n> replaced <r> pending moves, dropped <f> pending focus` when either is above 0; each replacement is a `.debug` line `effect superseded: <old kind> of window <k> by <new kind>`. Per switch |
| P1-68 | `EffectDispatcher.swift:255-258`; `LiveWindowSystem.swift:92-94` | a park whose landed position cannot be read back yields no landed event | `park of window <k>: landed position unread`. Rare |
| P1-69 | `EffectDispatcher.swift:182-192`; `Engine+Observing.swift:17, 33` | focus feedback consumed or confirmed silently | `activation pid <p> taken as koko's own focus`, `.debug`. Per focus |
| P1-71 | `LiveWindowSystem.swift:106-116`; `EffectDispatcher.swift:226-234` | the warp's `CGError` is ignored and `movePointer` is logged as done; a nil pointer location counts as "not on the display" | `warpPointer` returns the `CGError`; `movePointer failed CGError <e>` replaces `movePointer` on failure; `movePointer: pointer location unknown` when the location is nil. The existing `movePointer` and `movePointer skipped: already on the display` texts stay. Rare |
| P2-20 | `EffectDispatcher.swift:236-258` | done and failed both set `landings`; no per-effect duration | `effect <kind> window <k> done in <ms> ms`, `.debug`, and `.notice` over 1000 ms. Per effect |
| P2-21 | `EffectDispatcher.swift:201-221` | a lane backs up behind a hung app | `lane pid <p> backlog <n>` when a lane holds more than 5 pending. Rare |
| P2-22 | `EventLogLine.swift:184-190` | `not connected` is tagged for `switchTo`, `switchToNumber` and `focusDisplay` only | `event <n> display <key> not connected` for the other display-scoped events (`createWorkspace`, `chooseTemplate`, `chooseVariant`, `gather`, `addVariant`, `renameVariant`, `deleteVariant`, `delete`, `moveWorkspaceToDisplay`, `swapShownWorkspaces`). The three tagged kinds keep their tag on the `processed` line and get no second line |
| P2-23 | `EventLogLine.swift:108-180` | kinds lack payloads | `detail <n> <payload>`: for `observed`, `observation apps <a> answered <b> notAnswering <c> windows listed <w> locked <0/1> mouseDown <0/1> moving <m> destroyed <d> displays <k>` (`.debug`, `.notice` when locked or mouseDown is set and the observation gave no effects); for `activated`, `pid <p> window <id/none>` (`.debug`); for `appRulesChanged`, `rules <n> added <a> removed <r>`; for the variant and view events, the workspace id, variant count and active variant before and after, and the desk view before and after, only when one changed. Per event |
| P2-96 | `EffectDispatcher.swift:268-269`; `LiveWindowSystem.swift:100-102` | a refused `activateKoko` is silent (`NSApp.activate()` returns nothing) | `activateKoko requested \| not active after 300 ms (front: <pid>)`, `.error`, checked 300 ms after the call without holding the lane. Rare |

D-tier lines (P1-12 accepted, P1-15 `step`, P1-66 each replacement, P1-69, P2-20 done, P2-23 `.debug` cases) reach the unified log only until Issue 06 lands.

## Acceptance criteria

- [ ] The `processed` line is byte-identical for every event kind, in every case it has today. The `EventLogLineTests` strings stay as they are.
- [ ] Every event that produced effects is followed by one `effects of <n>:` line in the format above, at the level of its `processed` line, with the same `<n>`. An event with no effects writes none.
- [ ] `activated`, `parkLanded`, `pointer` and quiet `observed` events log at `.notice` when they had effects or changed the window keys or workspace ids; a no-op pointer move stays `.debug`. `launched` stays `.notice`.
- [ ] Each dispatcher drop or replacement in the table is counted for the event that caused it: batches dropped while stopped, pending moves replaced, pending focus dropped, pending effects dropped by `stop()`.
- [ ] `park landed window <k> ...` names the reason for each of the four outcomes.
- [ ] `warpPointer` reports its `CGError`; a failed warp writes `movePointer failed CGError <e>` and no `movePointer` line.
- [ ] `event <n> dropped: not launched` is written for a user command sent before launch and for none of the four machine events.
- [ ] No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`.
- [ ] Tests, written first and seen failing:
  - `EventLogLine` for each event kind, for the `effects of` text (order, empty kinds, `+<k>` past 20 keys), and for the level rule;
  - Engine tests with a fake dispatcher and the recording sink (Issue 03) for each row above;
  - the oracle fixture test in `e2e/src/oracles/events.test.ts`, with a fixture for each new line shape, showing that each parses as `other` and that the `processed` fixtures parse as before.

E2E: quick

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: The report's P1-66 row says "count per event at notice"; the line text above is this Issue's choice. P2-22 is a separate line instead of a wider `not connected` tag so that the `processed` line stays byte-identical, as the Issue 07 acceptance in the report asks. The slice note for P1-14 asks for `.debug` on machine events; the report row says `.error` for all, and this Issue follows the slice note for `observed`, `activated` and `pointer` because they keep arriving during shutdown. The P1-15 threshold of 50 ms is the report's; the slice note proposed 500 ms.
- 2026-12-02: The effect failure line (`effect not carried out`, P1-63) is Issue 05. The blocked-by here is 03 only, so the failure line and the `effects of <n>:` line can land in either order.
- 2026-12-02: `slow-app-moves` Issue 01 is now `ready-for-agent`: a park or restore that times out is retried for up to 30 s, each failed attempt writes a debug line, and only then the `effect not carried out:` line is written, unchanged. It edits the same dispatcher failure path as this Issue. Whichever lands second keeps the other's retry lines and builds on its failure line.
- 2026-12-02: Moved to Issue 23, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)):
  - P1-08;
  - P1-09, cut to effects only;
  - P2-23's `activated` payload, at notice.

  The rest stays here, with two corrections:
  - **P1-16, verified in the code:** before launch the core also accepts `launched`, `setAccordionPadding`, `setWaitingPlaceSettings` and `setPointerFollowsDisplay` (`WorkspaceState+Handle.swift:27-31`). The rule "every event except the four machine events" would write false `dropped: not launched` lines at every start.
  - **Tests:** the dispatcher is built inside the Engine, so the tests drive it through `FakeWindowSystem`. There is no fake dispatcher.
