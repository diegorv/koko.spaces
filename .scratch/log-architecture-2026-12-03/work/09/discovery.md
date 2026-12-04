# 09 discovery: the display change lines read the core's test of a display change

No `spec.md`. The decisions come from the ticket, the README's D1 and its ledger row for `EventChangeLines.lines`, and Issue 03 of this folder, which this builds on. Lines at b1b32487 under `Sources/` and `Tests/`; `docs/` and `e2e/` as the files are now. The lines of `Engine.swift`, `EventChangeLines.swift` and `WorkspaceState+Observed.swift` below are before Issue 03, which moves some of them: read the code as 03 left it.

## Re-checked at 8640db22 (after Issues 02, 03, 05, 06 and 10 landed)

- `WorkspaceState+Observed.swift`: `decide` takes `gate:` (`:128`); the `hasSameDisplays` call is at `:136` (was `:134`); `hasSameDisplays` at `:287-293`; the re-assert pending at `:368`.
- `Engine.swift`: the gate is asked at `:466-467`; `displaysChanged` at `:478-479`; `logChanges` at `:636` already takes `gate:`; `EventChangeLines.lines` is called at `:659`.
- `EventChangeLines.swift`: `:19-26` (doc and signature), `:30`, `:51`, `:53` as before; `displayChangeLine` `:404-429`, `shownLines` doc `:441-444`. Its `Transitions` no longer calls `hasSameDisplays` (03). The only Platform caller left is `Engine.swift:479`.
- `EventChangeLinesTests.swift`: the display tests at `:410`, `:421`, `:436`, `:446`, `:457` and the `texts` helper at `:132-136` as before. `lines` has 16 direct test call sites: they pass `gate: nil` (no default on the production signature, so the Engine cannot forget it).
- Engine tests: launch on more displays with `trustedEngine(displays:loggingTo:)` (`EngineDispatchTests.swift:109`); a frame change by `windowSystem.observe(displays:time:)` as `:626-656` does; bracket as `:1091-1114`.
- Issue 06 landed: `e2e/src/fixtures/events.ts` keeps what the oracle reads; nothing there changes here.

Today the change lines decide "the displays changed" from the ordered display ids (`EventChangeLines.swift:30`), and the processed line of the same step from the core's `hasSameDisplays` (`Engine.swift:473-474`; `WorkspaceState+Observed.swift:287-293`). The two disagree in two cases:

| Case | Ordered ids | `hasSameDisplays` | Today | After this Issue |
|---|---|---|---|---|
| A known display's frame changes alone (resolution, "More Space", a move in Arrange with the same main display) | same | false | `displays changed`, no `display change:` line | `displays changed` and a `display change:` line (new) |
| Three or more displays, the non-main ones listed in another order | differ | true | `displays same` and a `display change: displays 3 -> 3 …` line | `displays same`, no line |

They agree everywhere else: another set of ids changes the configuration, and another main display changes both the main id and the order, since the state stores the main display first (`WorkspaceState+Observed.swift:137`, `WorkspaceState+DisplayChange.swift:56`). A visible frame alone (the Dock) changes neither.

## What was checked about the order

- The core keeps the observation's order after the main display, in both adoption branches (`Observed.swift:137`, `DisplayChange.swift:56`), and `hasSameDisplays` does not read order: the configuration id sorts its keys (`DisplayConfigurationID.swift:7`) and frames are matched by id (`Observed.swift:290-292`).
- The live reader sorts nothing: `identifiedScreens` maps `NSScreen.screens` in its order (`LiveDisplayProvider.swift:39-46`), and `DisplayID.identify` returns ids "in the order given" (`DisplayID.swift:25-36`).
- So the line is order sensitive in the code, with three or more displays. Not checked: whether macOS ever returns `NSScreen.screens` in another order between two reads. From memory its documentation fixes only the first screen. No three-display log was read.

## Files that change

- `Sources/KokoCore/Workspace/ObservationGate.swift` (Issue 03's file): `package var isDisplayChange: Bool { unsettled == .displaysUnsettled }`, with a `///` doc: the observation's displays differ from the state's in configuration, main display or a known display's frame; computed whatever `ignored` says; the state may still not take them (`adoptDisplays` refuses displays with no main display). It is exact: 03's `unsettled` is `displaysUnsettled` whenever `hasSameDisplays` is false, also with a re-assert pending.
- `WorkspaceState+Observed.swift:134`: `let isSameConfiguration = !gate.isDisplayChange`, from the gate `observeFilling` passes to `decide` (Issue 03). Same value: `observeFilling` asks the gate as its first step and nothing writes `displays` before `:134`. `hasSameDisplays` (`:287`) then has one caller, `observationGate(for:)`, and loses `package` (no test calls it; the Platform callers at `Engine.swift:474`, `:567` and `EventChangeLines.swift:502` are gone after 03 and this Issue).
- `EventChangeLines.swift`:
  - `lines(before:after:event:index:gate:)` takes `gate: ObservationGate?`.
  - `:30` becomes `let displaysChanged = gate?.isDisplayChange == true && before.displays != after.displays`. `Display` is `Equatable` (`Display.swift:2`).
  - `:51` and `:53` read it as today. `displayChangeLine` (`:406-430`), `returningLines` (`:432-440`) and `shownLines` (`:446-465`) keep their code.
  - The docs at `:19-25` and `:442-445` say where "changed" comes from.
- `Engine.swift`: `:473-474` becomes `gate?.isDisplayChange ?? false`, from the gate 03 asks after `:463`. `logChanges` (`:632`) passes the gate to `EventChangeLines.lines` (`:653`); it already takes it for `Transitions` after 03.
- Tests: `Tests/KokoCoreTests/ObservationGateTests.swift` (03's file), `Tests/KokoPlatformTests/EventChangeLinesTests.swift`, `Tests/KokoPlatformTests/EngineDispatchTests.swift`.
- Docs: `docs/spec/persistence-and-recovery.md:246`, `:251`, `:269`, `:292`.

## Why the fact of the states is in the condition

The gate is asked of the state before, so it says how the core takes the observation. Three paths take no displays although the gate says display change:

- an ignored observation (locked, no displays; `Observed.swift:58`), where the state does not change;
- an observation before the launch (`isLaunched` is in the `:58` guard and outside the gate, by Issue 03);
- an observation with other displays and no main display: `hasSameDisplays` is false, `adoptDisplays` returns at once (`DisplayChange.swift:52`), `decide` goes on with the old displays, unsettled, and the desk is re-asserted. The spec says such displays do "not replace koko's displays" (`docs/spec/displays.md:161`).

`before.displays != after.displays` is false in all three, so no line is written and the Engine tests no guard of its own (no `isLaunched`, no `ignored == nil`). It is a fact of the two states, which D1 lets a builder read. It is not a copy of `hasSameDisplays`: alone it would also be true for a Dock change and for a new order, and the gate rules those out.

## The text of the new line

`displayChangeLine` (`EventChangeLines.swift:406-430`) writes the display counts, the configuration before and after, and each workspace whose arrangement for the new configuration was reused or seeded. With the configuration unchanged, every workspace that has an arrangement for it had it before, so all are `reused` and none `seeded`. On the line tests' desk (`EventChangeLinesTests.swift:41`), with the laptop at another frame:

`12 display change: displays 2 -> 2 configuration 37D8832A#0,9C1F04B2#0 -> 37D8832A#0,9C1F04B2#0 arrangement reused ws 1,2 seeded ws none`, private part `9C1F04B2#0,built-in -> 9C1F04B2#0,built-in`.

Proposed by the 2026-12-03 audit; owner to confirm before the run. This is derived by reading the builder, not by running it. A change of main display gets this text today by the same reading; no test pins that either.

Alternative the owner may prefer: keep the lines as they are, fix only the order case, and add to `docs/spec/persistence-and-recovery.md:251` that a change of frames alone writes no `display change:` line (the processed line's `displays changed` is then its only trace). A third form was weighed and left out: a word after the configuration that says what changed (`frames`, `main`). It is a fact the builder can read, but it is a new format for every reader of the line, and nobody asked for it.

## The processed line's word

- Today: `!before.hasSameDisplays(as: observation)` for every observation, whatever the core did with it (`Engine.swift:473-474`). `level` keeps such a line at `.notice` (`EventLogLine.swift:70`).
- It should read the gate: one ask per observation, and the same value as the change lines. `gate.isDisplayChange` is the same Bool, so no text and no level changes. Issue 03 lists this line under "These stay"; this Issue changes only where the Bool comes from.
- For an observation the core ignored, the word and the change lines differ on purpose: the word is about the observation, the lines about the state. The spec sentence at `:246` already says "whether its displays differ from the state's".
- Making the word follow what the core did (an ignored observation says `displays same`, or no word) is a text and level change. Left to the owner; not built here.

## Every consumer of these texts

- Swift literals, change lines: `EventChangeLinesTests.swift:415` and `:441` (`display change:`), `:416`, `:431` (`display gone`), `:432`, `:442`, `:454`, `:469`, `:473` (`shows ws … via …`). All stay; the tests at `:410`, `:421`, `:436`, `:446`, `:457` gain a gate argument. The private helper `texts` (`:132-136`) passes `gate: nil` by default.
- Swift literals, processed line: `EventLogLineTests.swift:115-129` (the two words), `:236-252` and `:303-309` (the level). Unchanged: the builder still takes a Bool.
- e2e fixtures: `e2e/src/fixtures/events.ts:51`, `:53` (processed) and `:136-145` (`displayChange`, `displayGone`, `displayGoneHeld`, `viaHeld`, `viaReturning`, `viaPrevious`, `viaNew`, `viaHidden`). `fixtures.test.ts:14-22` checks that each named test exists and its literal is in the file; names and literals stay. No fixture for the new text: it has the shape of `displayChange`, and Issue 06 removes fixtures the oracle does not read.
- The oracle: `e2e/src/oracles/events.ts:38` (the processed regex, `(?: displays (changed|same))?`) and `:59`; `events.test.ts:82-83`. Nothing else in `e2e/src` reads the parsed `displays` field (searched). Hand-written lines with the word: `e2e/src/scenarios-test/fakes.ts:188`, `:190`; `e2e/src/probe/probe-bodies.test.ts:271`, `:648`, `:683`. All unchanged.
- Spec: `docs/spec/persistence-and-recovery.md:246` (processed), `:251` (the Displays sentence), `:292` (multi-display status of the display lines); `docs/spec/displays.md:161` and `:252` define a display change and are not edited.
- `docs/manual-checks.md:591` reads `observed … displays changed` for a lid closing: unchanged.

## Plan (tests first)

1. Characterization tests in `ObservationGateTests`, without the new member, through `handle` with the button down, where a display change shows as `isDeskReassertPending` (`Observed.swift:368`): a frame alone (pending, frame taken); three displays with the two non-main ones in the other order (not pending, order taken); a visible frame alone (not pending, taken); a changed frame with no main display in the observation (pending, displays not taken). Run them on the core as 03 left it, see them pass, commit as `test:`.
2. Rows for `isDisplayChange` in the same file. They fail to compile. Add the member, switch `:134`, drop `package` from `hasSameDisplays`. Run the whole `KokoCoreTests` with no existing test edited.
3. Line tests in `EventChangeLinesTests`: the frame-only line and its private part; another order with a gate that says no change; a gate that says change with equal displays; differing displays with no gate. They fail to compile (no `gate:`). Give the five existing display tests a gate that says display change, built with 03's `ObservationGate(ignored:unsettled:waitsForButtonUp:)`.
4. Engine tests in `EngineDispatchTests`, through the real core with `FakeDisplayProvider` (`Tests/KokoPlatformTests/Support/FakeDisplayProvider.swift:7`): the same display at another resolution; three displays then another order; a locked observation with another display set. Before step 5 the first fails for a missing line and the second for a `display change:` line that should not be there: these reproduce the finding. The third passes before too.
5. Change `EventChangeLines.lines` and its docs, and the Engine (`:473-474`, `logChanges`).
6. Edit the spec. Run `swift format lint --strict` and `bun test` in `e2e`.

Suggested commits: (1) `test:` the characterization tests, (2) the member, its rows and `decide`, (3) the builder, the Engine and their tests, (4) the spec.

## Defaults taken (open questions)

- The text of the frame-only line is the builder's text today, unchanged (owner to confirm).
- The condition is the gate and the fact of the states (owner to confirm; alternative: the gate alone).
- `decide`'s `:134` reads the gate (owner to confirm; alternative: no edit there).
- The processed word keeps its meaning and its texts.
- The launch writes no display change line, as today (`EventChangeLines.swift:50-56`). A relaunch whose displays changed while koko was stopped is a display change in the core (`WorkspaceState+Relaunch.swift:54`), and its only trace stays the launch line's `displays <n> -> <m>` and the `display gone` lines.
- `returningLines` is not gated on a display change today (`:52`) and stays so.
- No manual check and no `E2E:` line: nothing changes on the desk.

## Risks

- A new line at `.notice` for each observation the core takes as a display change and adopts. A display dragged in Arrange, or a resolution picked in System Settings, may give several in a row; each one is a real adoption. How many is not measured.
- `:134` is in the observation path. The value is the same by construction; the proof is the characterization tests committed green first and the core suite passing with no test edited.
- `bug-audit-2026-12-01` Issue 03 edits `decide` near `:134`-`:145`. It does not change `hasSameDisplays`, so only a textual conflict is possible.
- `change-cost-refactor` Issue 12 moves the observation case after 02 and 03 of this folder; if it runs before this Issue, `:134` is where it left it.
- The four line tests that passed `.switchToPrevious` with other displays now pass a gate, so they no longer pair an event with states it cannot produce.

## Not checked

- Nothing was built or run. Every "today" text for a main-display change and for the order case is read from the code.
- Whether `NSScreen.screens` changes order between reads, and its documented guarantees.
- Whether macOS ever reports displays with no main one (the menu-bar screen without a UUID).
- Whether an observation can reach `process` before the launch.
- Any log of a real resolution or Arrange change, on one display or two.
- Whether the same-configuration line reads well to the owner in `koko log`.

## For Issue 04

- `EventChangeLines.lines` takes `gate:`. `changed` already takes the gate for `Transitions`, and passes the same one.
- The processed line's `displaysChanged` is the gate's `isDisplayChange`, so `handled` takes the gate, or the Bool, from `process`. 04's discovery (`work/04/discovery.md:19`) says it is "computed inside" `handled`: after this Issue there is nothing left to compute it from outside the core, since `hasSameDisplays` is not `package`.
- A step whose observation changes a frame alone holds one more line. If 04's pinning tests include a display change, their list is taken after this Issue.
- No line text changes for a plug, an unplug or a main-display change.
