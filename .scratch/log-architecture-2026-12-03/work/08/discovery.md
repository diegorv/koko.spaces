# 08 discovery: the branch a switch took comes from the core

No `spec.md`. The decisions come from the ticket, the README's D1 and its ledger row for `ActionLines.switchLine`. Lines at b1b32487; `Sources/` and `Tests/` have not moved since. `docs/` and `e2e/` lines are taken from the files as they are on this branch. Written by reading the code only. Nothing was built or run.

`ActionLines.switchLine` (`ActionLines.swift:19-39`) takes a switch's refusal from the core's query (`:22-27`) and works the outcome out from `desk.shown` before and after (`:31`, `:34`, `:37`), and the suffix from `preferredDisplays` and the event's kind (`:54-62`). The core decides the same things in `switchDesk` (`WorkspaceState+Switch.swift:115-129`) and `ownDisplay(of:)` (`:76-81`). The pattern to follow is the refusal half of the same query, built by `logging-audit-2026-12-02` Issue 11: a value the rule's own guard reads.

## The core's branches and the builder's copy

| Outcome | Core (`WorkspaceState+Switch.swift`) | Builder (`ActionLines.swift`) | Equal? |
|---|---|---|---|
| `focus only` | first test: another display shows the target (`:119`); the focus goes there, `desk.shown` is not written (`:120-121`) | last, by elimination (`:37-38`); the display is the first entry of `before.desk.shown` with that workspace | Yes on a valid state. With invariant 9 broken the core says focus only and the builder says re-assert |
| `re-assert` | second test: the display shows the target (`:124`) | second test: `before.desk.shown[display]` is the workspace (`:34`) | Yes on a valid state |
| `switched` | the rest: `previous`, `shown` and `held` are written (`:125-127`) | first test: `shown[display]` differs before and after (`:31`) | Yes: the core writes `shown[display]` only here, and only with another workspace |
| ` via preferred` / ` via other` | for a switch with no display, `ownDisplay(of:)` returns the preferred display when one is connected (`:77`), else the parking or main display (`:78-80`). A switch that names a display chooses none (`WorkspaceState+SwitchCheck.swift:91-92`) | `number.flatMap { before.preferredDisplays[$0] } == display` (`:57-58`), for `switchToNumber` and `switchToOwnDisplay` (`:56`) | Yes: `ownDisplay(of:)`'s first branch returns exactly that value |

Every route ends in `switchDesk`: `switchTo` (`:37`), `switchToOwnDisplay` (`:55`, `:58` through `switchTo`, `:65`) and `switchToPrevious` (`:171` through `switchTo`). A hidden workspace opened by `switchToOwnDisplay` always takes `switched`: no display shows it, so `:119` and `:124` are both false.

## Query or report

D1's test: does the decision depend only on the state before the event and the event?

- `switchDesk` reads `desk.shown[display]` and `workspaces` in its guard (`:116`, `SwitchCheck.swift:112-113`), then `display(otherThan:showing:)` (`:119`, which reads `desk.shown`, `:148`), then `target != active` (`:124`).
- One write comes before the last two reads: `endModes(changing:)` (`:117`). It writes `desk.view` (`:139`) and, through `endBuildMode`, `desk.view`, `desk.buildDisplay` and `namePrompt` (`WorkspaceState+BuildMode.swift:66-70`). None of them is `desk.shown` or `workspaces`. `switchTo` already reads `display(otherThan:showing:)` before that write (`:36`), so the core relies on this today.
- `ownDisplay(of:)` is a pure function of the state (`:76-81`), called from the guard (`SwitchCheck.swift:126`).
- The Engine asks the query of the state the rule gets: `let before = state` (`Engine.swift:463`) is taken after the landed parks (`:457`) and right before `state.handle` (`:465-467`). The skip at `:466` applies to an `activated` event only (`Engine.swift:719-726`). `handle` writes nothing before `apply` reaches the switch case (`WorkspaceState+Handle.swift:26-37`, `:95-104`).

So the answer is yes, and the mechanism is the query. A report through `handle`'s inout overload is for a value that exists only while the rule runs (Issue 02's drop). It would also be the third out-value of `handle`, after `acceptedFreePlacement` and Issue 02's report, which D1 says folds them into one struct first.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+SwitchCheck.swift`:
  - after `SwitchTarget` (`:21-29`), a new `package enum SwitchBranch: Equatable, Sendable` with `switched`, `reassert` and `focusOnly(shownOn: DisplayID)`, each with a `///` doc. It has a payload, so it carries no raw value and the builder formats it (D1).
  - `SwitchTarget` gains `branch: SwitchBranch` and `isOnPreferredDisplay: Bool` (whether `display` is the workspace's preferred display), and its `init` takes both. Its doc (`:17-20`) names them.
  - `deskSwitchCheck(to:on:)` (`:111-115`) returns `Result<(active: WorkspaceID, branch: SwitchBranch), SwitchRefusal>`, a labelled tuple as `ownDisplayCheck` returns (`:121`). After its two guards: `focusOnly(shownOn:)` when `display(otherThan:showing:)` gives a display, else `reassert` when `target == active`, else `switched`. That is `switchDesk`'s order.
  - `switchTarget(of:)` (`:49-72`): the three routes build the `SwitchTarget` from the check's branch and from `preferredDisplay(of:) == display`. One private helper can replace the three near-equal closures (`:55-57`, `:60-62`, `:66-68`). The `.on` and `.previous` routes hold a `WorkspaceID`; the workspace exists once `deskSwitchCheck` passed (`:113`).
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`:
  - `switchDesk` (`:115-129`): `guard case .success(let check)`, `endModes`, `desktopClickDisplay = nil`, then a `switch check.branch` with the three bodies of today (`:120-121`, `:123-124`, `:123` and `:125-128`). No `default:` (SW-40).
  - `switchTo` (`:34-39`): `other` is the display of `check.branch` when it is `focusOnly`, else nil. `:36` goes.
  - `ownDisplay(of:)` (`:76-81`): its first line reads a new `func preferredDisplay(of workspace: Workspace) -> DisplayID?` beside it, which holds `workspace.number.flatMap { preferredDisplays[$0] }`.
  - `switchToOwnDisplay` (`:50-67`) is not edited: its guard at `:64` ignores the payload.
  - `display(otherThan:showing:)` (`:147-149`) stays; `deskSwitchCheck` and `CommandResolver` call it.
- `Sources/KokoPlatform/Engine/ActionLines.swift`: `switchLine(_:before:index:)`. After the refusal (`:22-27`), a `switch` over `switched.branch` writes the three texts of `:32`, `:35` and `:38`, with the `focusOnly` display's key in place of `shownOn?.key ?? "none"`. `via` (`:54-62`) keeps its event match and takes `isOnPreferredDisplay` in place of `number`, `display` and `before`. `number` (`:29`) stays: a fact of the state before. The docs at `:3-8`, `:10-18` and `:51-53` are rewritten.
- `Sources/KokoPlatform/Engine/Engine.swift:633`: the call loses `after: state`. `logChanges`'s doc (`:623-631`) does not name the argument and stays.
- `Tests/KokoCoreTests/SwitchBranchTests.swift`, new (one type, SW-42).
- `Tests/KokoCoreTests/SwitchCheckTests.swift:105-124`, `:165`: the eight `SwitchTarget(workspace:display:)` values gain the two fields. The suite's doc (`:4-7`) names the branch.
- `Tests/KokoPlatformTests/ActionLinesTests.swift`: the helper (`:71-75`) and the loop (`:175-177`) drop `after:`; one new test.
- `docs/spec/persistence-and-recovery.md:257` and the evidence at `:269`.
- Unchanged: `WorkspaceState+Handle.swift`, `EngineDispatchTests.swift`, `e2e/src/fixtures/events.ts:265-272`, `e2e/src/oracles/events.test.ts:143`, `docs/swift.md`, the README.

## What proves no text changes

- The literals of the builder: `switch refused: ` (`ActionLines.swift:25`), `switch ws … number …` (`:30`), ` switched on ` (`:32`), ` already shown on …: re-assert` (`:35`), ` shown on …: focus only` (`:38`), ` via preferred` and ` via other` (`:58`). Each stays in the file.
- `ActionLinesTests.swift`, with no literal edited: `switched` (`:88-89`), with ` via other` on a named display (`:91-92`); the six suffix rows (`:103-120`); `re-assert` (`:125-132`); `focus only` (`:137-143`); `number none` (`:148`); the six refusals (`:154-159`); no line for another event (`:185-187`).
- `EngineDispatchTests.swift:1199-1224`, through the real core on one display: `refused: no previous`, no switch line for `createWorkspace`, `switched`, `re-assert`, `refused: no workspace`.
- `e2e/src/fixtures/events.ts:266-272` names five of those tests with seven literals, and `fixtures.test.ts` checks each name and literal against `ActionLinesTests.swift`. `events.test.ts:143` checks the oracle reads each as `other`.
- The one difference is on a state that breaks invariant 9, in the ticket's decisions. `shown on none: focus only` goes, and nothing could write it.

## Plan (tests first)

1. Write `SwitchBranchTests` without the new type: the ticket's table, through `handle`, on the desk `SwitchCheckTests` builds (`SwitchCheckTests.swift:22-31`: the MacBook shows Workspace 1 with 3 as its previous, the AW2724HF shows 2), with `state.prefer` for nothing yet. A previous on the other display is set as `OtherDisplayWorkspaceTests.swift:50` sets it. The last row sets `state.desk.shown` by hand (`desk` is `package var`, `WorkspaceState.swift:11`) and checks no invariants. Run on the unchanged core, see them pass, commit as `test:`.
2. Add the query rows and the preferred rows on top. They fail to compile: `SwitchTarget` has no `branch`.
3. Add `SwitchBranch`, the two fields and `preferredDisplay(of:)`; change `deskSwitchCheck`, `switchTarget(of:)`, `switchDesk`, `switchTo` and `ownDisplay(of:)`. Update the eight values in `SwitchCheckTests`. `ActionLines.swift` still compiles: it builds no `SwitchTarget`. Run the whole `KokoCoreTests`; no other test is edited.
4. In `ActionLinesTests`, add `with a workspace shown on two displays the line follows the core: focus only`. See it fail at base with the `re-assert` text. Then change `switchLine` and `via`, drop `after:` in the helper, the loop and `Engine.swift:633`. Run `ActionLinesTests` and `EngineDispatchTests`.
5. Edit the spec. Run `swift format lint --strict` and `bun test` in `e2e`.

Suggested commits: (1) `test:` the characterization table, (2) the branch in the query and the rules, (3) `ActionLines`, its tests and the Engine call, (4) the spec.

## Tests per branch

| Branch | Characterization, on the state after | Query row |
|---|---|---|
| `switched` | `shown[display]` is the target, `previous[display]` is what it showed, the display has the focus; five event forms, and one during show all | `.switched` |
| `reassert` | `shown` and `previous` unchanged, the display has the focus; by id, by number, by a previous that is shown | `.reassert` |
| `focusOnly` | `shown` and `previous` unchanged, the other display has the focus; by id, by number, by previous, by `switchToOwnDisplay` | `.focusOnly(shownOn: external)` |
| the order | both displays show Workspace 1: the other display gets the focus | `.focusOnly(shownOn: external)` |
| preferred | already pinned: `PreferredDisplaySwitchTests.swift:101` (opens on the preferred display), `:117` (no connected preferred display), `:266` (a named display wins) | `isOnPreferredDisplay` true three ways, false two ways |

Existing behavior tests that also guard the edit, read by name and not run: `SwitchTests`, `OtherDisplayWorkspaceTests.swift:43` and `:69` (focus only by three forms, and with a mode ending), `FocusedDisplaySwitchTests`, `SwitchCheckTests.swift:127` (refused exactly when only announced).

## Defaults taken (open questions)

- The event match for the suffix stays in the builder (ticket decision, owner to confirm).
- On the invariant-9 state the line follows the core (ticket decision, owner to confirm). To keep `re-assert` there, the query would have to test in the builder's order, which is not `switchDesk`'s.
- `isOnPreferredDisplay` is set for every switch that goes ahead, also a `re-assert` or `focus only`, where the line does not print it. Computing it only for `switched` would put a second branch in the query for no reader.
- The builder still asks the query itself. Having `process` ask once and pass the result is Issue 04's shape to choose; nothing else reads it.
- No new Engine test. The Engine change is one dropped argument, and `EngineDispatchTests.swift:1199` already runs three of the outcomes through the real core.
- `fillerWorkspace`'s own preferred lookup (`WorkspaceState+DisplayAssignment.swift:82`) is not moved to `preferredDisplay(of:)`: it feeds no log line and caches the dictionary on purpose (`:80-81`).

## Risks

- `switchDesk` is on every switch path, and three other rules call it (`Observed.swift:563`, `Delete.swift:86`, `AppRules.swift:124`). Each edit gives the same value as before; the proof is the characterization table, green before the change, and the core suite with no behavior test edited.
- The branch is now read before `endModes` instead of after. It is the same value as long as `endModes` never writes `desk.shown`. The show-all row pins it; a mode that ended by changing `desk.shown` would need the check asked again.
- `SwitchCheckTests` is edited, which the model Issue 03 avoids. The eight expectations get stricter and none goes.
- Issue 04 moves the call this Issue edits; see the ticket's comment. `bug-audit-2026-12-02` Issue 05 (needs-triage) cites `switchDesk`'s `guard target != active` (`Switch.swift:124`), which becomes the `reassert` case; its fix is in the move and swap rules.
- A future switch branch that does not go through `deskSwitchCheck` gets no word, as with the refusals.

## Not checked

- Nothing was compiled or run. The red test of step 4 and the passing table of step 1 are read from the code.
- No two-display hand test exists for `focus only` or ` via preferred`.
- `e2e/src/fixtures/fixtures.test.ts` was not opened; what it checks is taken from Issue 03 of this folder.
- The ADRs were not re-read for a rule on the query's shape; ADR-0010 and ADR-0017 are cited only through the code's own doc comments.
- Other open Issues that name `WorkspaceState+Switch.swift` (`bug-audit-2026-11-30` 09, `bug-audit-2026-12-01` 01, `koko-activation` 01) were checked by a search for their line citations only: the two that cite lines cite `:294` and `focusEffect(on:)`, and 09 cites the file with no line.
