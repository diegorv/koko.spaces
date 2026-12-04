# 10: The processed line drops its ` not connected` marker

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** `EventLogLine.processed` stops writing ` not connected` after an event's key. Its `connected:` parameter and the builder's own list of events (`namedDisplay`) are deleted, and `Engine.process` stops passing the connected display ids. No file under `Sources/KokoCore` changes, and nothing koko does on the desk changes. The log changes in one way: the processed line of a `switchTo`, `switchToNumber` or `focusDisplay` that names a display that is not connected no longer carries the two words. A refused switch still says why on its own line, `switch refused: display gone`, which comes from the core (`switchTarget(of:)`), and a new Engine test pins that line for a switch naming a gone display.

**Order:** run this before Issue 04 of this folder, which is blocked by it: its `handled` point then has no display list to pass. `change-cost-refactor` Issues 03 and 04 pin and then move `namedDisplay` into the core as a trait of `Event`. Both were edited on 2026-12-03 to leave the named display out (03 pins four lists, 04 builds four traits and leaves `namedDisplay` alone), so either landing order works: if they landed first, `namedDisplay` is still in the builder and this Issue deletes it, and the `connected:` argument goes from the calls in 03's table test too. Do not run this folder and `change-cost-refactor` at the same time (the README says so).

Source: the log architecture audit of 2026-12-03 (README ledger row "the processed line's ` not connected`"). Discovery: [work/10/discovery.md](../work/10/discovery.md), written for the earlier plan (a core query); its sections "What the code does today", "Reachability, checked" and "Consumers of the marker text" hold, and its "Files that change" does not apply.
Decisions:
- **Drop the marker; build no query.** Decided by the owner on 2026-12-03, over the filing session's first plan, a `package` query `namesGoneDisplay(_:)` that four rules would read. The builder's list is a copy of a core guard (README D1), and removing the copy also satisfies D1. The cost, accepted by the owner: a `focusDisplay` naming a gone display writes `#n focusDisplay <key> queued 0 effects 0` and no reason. The command resolver refuses that display before the event exists (`CommandResolver.swift:355-362`), and the menu sends a display it just drew (`WorkspacesPageView.swift:368`), so no user path reaches it. `koko log --category events` loses a word that older day files hold.
- **`createWorkspace` gets no marker.** It never had one (the builder's list omitted it), and with the marker gone the question is closed.
- The core's own guards are untouched: `connected(_:)`, `displayActedOn(naming:)` and the four rules that refuse a gone display stay as they are (`WorkspaceState+Handle.swift:118-124`, `:258-274`; `WorkspaceState+SwitchCheck.swift:87-92`).
- **For Issue 04 of this folder:** `handled` passes no display list and asks the core nothing about a gone display. Issue 04's pinning scenario for a `focusDisplay` naming a display that is not connected then pins a processed line without the marker.

## Problem and evidence

Lines at b1b32487 for `Sources/` and `Tests/` (nothing under them changed since). `docs/` and `e2e/` lines are as the files stand.

- **The line decides it from its own list.** `EventLogLine.processed` (`EventLogLine.swift:45-58`) writes ` not connected` when `namedDisplay(event)` is not among `connected`, the ids `Engine.process` hands it (`Engine.swift:475-478`: `connected: before.displays.map(\.id)`). `namedDisplay` (`EventLogLine.swift:306-314`) lists `switchTo` and `switchToNumber` with a display, and `focusDisplay`, and ends in `default: nil`, against SW-40.
- **The core has its own guard, and the lists differ.** The core refuses four events that name a gone display (`switchTo`, `switchToNumber`, `focusDisplay`, `createWorkspace`); the line's list names three.
- **The one reachable case already has a line from the core.** A `koko://switch?number=N&display=<key>` URL names any key that parses (`AppDelegate.swift:46`, no connected check). For a gone display the Engine writes two lines about the same refusal: `#n switchToNumber N display <key> not connected queued …` (this marker) and `n switch refused: display gone` (`ActionLines.switchLine`, from `switchTarget(of:)`, `ActionLines.swift:19-26`). The CLI refuses a gone display before it sends `switchTo`, `focusDisplay` or `createWorkspace` (`docs/spec/cli.md:757`).
- **Who reads the marker.** Only tests. `EventLogLineTests."a switch or a focus naming a display that is not connected says so after its key"` (`EventLogLineTests.swift:144-164`) pins three texts; `e2e/src/fixtures/events.ts:40-49` copies them (`switchToNumberGone`, `switchToGone`, `focusDisplayGone`, in the `tested` group) and `e2e/src/oracles/events.test.ts:80-81` checks that the oracle's `processed` regex keeps the two words in `args`. No scenario, driver or probe reads it. No Engine test checks the marker.

Multiple displays, per behavior (the owner has not hand-tested more than one display):
- **A named display that is not connected is refused** (the core, four events): unchanged; core tests on built states and one Engine test with fake displays. No hand check on a real unplug or a stale bar key is recorded.
- **The log of a switch URL naming a gone display:** the new Engine test runs on one fake display with a made-up gone key. Never read in `koko log` on a real Mac.

## Acceptance criteria

- [ ] **The Engine test, first:** in `EngineDispatchTests` (with `launchedEngine(loggingTo:)` and `records(in:)`), a test processes a `switchToNumber` and a `focusDisplay`, each naming a made-up display that is not connected. It checks the `events` records: the switch's processed line is `#<n> switchToNumber <N> display <key> queued …` with no ` not connected`, the line `<n> switch refused: display gone` follows it, and the focus's processed line is `#<n> focusDisplay <key> queued 0 effects 0`. Written before any change under `Sources/` and seen failing on the two processed lines, which carry the marker today; the `switch refused` check passes before too.
- [ ] **The builder:** `EventLogLine.processed` has no `connected:` parameter and writes no ` not connected`. `namedDisplay` (`EventLogLine.swift:306-314`) is deleted, and the doc at `:39-44` no longer describes the marker. No other text of the processed line changes.
- [ ] **The Engine:** `process` no longer passes `connected:` (`Engine.swift:475-478`). No file under `Sources/KokoCore` changes.
- [ ] **The builder's tests:** in `EventLogLineTests`, the test at `:144-164` is deleted, and the `connected:` argument goes from every other call (the `alone` helper at `:17` and the calls below it), and from any other call under `Tests/`. No other literal changes.
- [ ] **e2e:** `e2e/src/fixtures/events.ts` loses `switchToNumberGone`, `switchToGone` and `focusDisplayGone` (`:40-49`), and `e2e/src/oracles/events.test.ts` loses the two `expect` lines that read them (`:80-81`); `fixtures.test.ts` fails on a named Swift test that no longer exists. The oracle is untouched. `bun test` and `bun run typecheck` in `e2e` pass.
- [ ] **Spec:** in `docs/spec/bar-bridge.md:105`, "the event log records `not connected`" becomes "the event log records `switch refused: display gone`", and the Evidence (`:107`) swaps the `EventLogLineTests` name for the new Engine test. No sentence of `docs/spec/persistence-and-recovery.md` names the marker today; its Evidence (`:269`) names the new Engine test.
- [ ] `swift format lint --strict` is clean, and `swift test` for `KokoCoreTests` and `KokoPlatformTests` passes.

## Comments

- 2026-12-03: Filed from the audit's finding on the processed line's ` not connected` (README ledger), as a core query that four rules read. Lines for `Sources/` and `Tests/` are at b1b32487. No `E2E:` line: no runnable scenario covers a gone display, and nothing changes on the desk.
- 2026-12-03: Rewritten after the owner chose to drop the marker and build no query. `change-cost-refactor` Issues 03 and 04 were edited the same day: 03 pins no named display, and 04 builds four traits.
