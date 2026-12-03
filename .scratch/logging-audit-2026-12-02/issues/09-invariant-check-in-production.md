# 09: A broken state invariant is written once as a fault, naming the event that broke it

**Status:** ready-for-agent
**Blocked by:** none

**What to build:**
- **The check.** In `Engine.process`, for every event but `pointer`, run `state.invariantViolations()` after the event's change lines and before the state is persisted.
- **The line.** Write each violation that was not open after the previous check as `invariant broken <invariant> at #<n> <kind>: <detail>`, in category `events`, at `.fault`. `<n>` and `<kind>` are the event's index and kind, as on its `processed` line. A violation that stays open writes nothing more. One that clears and comes back is written again. A violation is told apart by its invariant and its detail.
- **Public details.** The detail strings of `invariantViolations()` name a variant by its index and name no bundle id, so the whole line is public.
- **No trap on a repeated number.** `VariantMirror.init(_:)` keeps the last workspace with a number, as `variantDefinitions` does, instead of trapping.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 09, rows P1-131 and P2-94). Cut at triage on 2026-12-03 to the review's minimal slice ([validate-03-04-09](../work/mvp-ranking/validate-03-04-09.md), Issue 09; [ranking](../work/mvp-ranking/ranking.md), sections 5 and 8).
Decisions: D4, recommended and taken at triage: a new line with no oracle prefix. D7, recommended and taken at triage in this form: the check runs after every event but `pointer`, `.fault` once per violation, with no timing test.

## Problem and evidence

- **The check exists and only tests call it.** `WorkspaceState.invariantViolations()` (`Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:5`) checks 13 rules (`Invariant.swift`). Its callers are all under `Tests/`, among them a random test that runs it after each of 1,000 steps per seed.
- **In production a broken invariant surfaces later as an unrelated symptom,** because the code around it guards instead of failing: `WorkspaceState+Membership.swift:45, 92, 104` and `WorkspaceState+Observed.swift:450, 473-474, 555, 711-713` skip an orphan window or a missing member, and `ReadModel.swift:395` drops a member with no window.
- **The events most likely to break the state are not in the file.** A quiet `observed`, `activated`, `parkLanded` or `pointer` event is `.debug` (`Sources/KokoPlatform/Engine/EventLogLine.swift:65`). So the line must carry its event's index and kind: without them it would sit under an unrelated notice line. `EventLogLine.kind` is private (`:172`); the new line's text is built in `EventLogLine`, next to it.
- **A repeated workspace number traps on every state write, with no line.** `VariantMirror.init(_:)` builds `owners` with `Dictionary(uniqueKeysWithValues:)` (`Sources/KokoCore/RuntimeState/VariantMirror.swift:14-17`), and the mirror is built on each state write and settings save. `variantDefinitions` keeps the **last** workspace with a number (`WorkspaceState+VariantDefinitions.swift:10-23`, a plain assignment in a loop). The mirror must keep the last one too: keeping the first would pair one workspace's id with another's definitions, and reconcile could move variant definitions between workspaces.
- **Names in the details.** Four details print a variant's name (`WorkspaceState+Invariants.swift:145, 149, 159, 191`) and one prints a bundle id (`:166`). Every other detail prints only integer ids (`WorkspaceID`, `ZoneID`), window keys and display keys. No test reads `InvariantViolation.detail`; `InvariantTests` asserts on `.invariant`.

Line (category `events`, `.fault`):

`invariant broken <invariant> at #<n> <kind>: <detail>`

For example `invariant broken everyWindowInExactlyOneWorkspace at #812 observed: 306 is in 0 workspaces`. It does not start with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, so the e2e oracle reads it as `other` (`e2e/src/oracles/events.ts:36-41`). Volume: should be never.

Cost, from the review's reading of the code, not measured: one pass over the state, tens of µs in release on a large desk. The Engine already copies and compares the whole state on every event.

Multiple displays: rules 1 (`deskRefersToExistingWorkspaces`), 9 (`noWorkspaceShownTwice`) and `windowsOnAConnectedDisplay` are about displays, and an unplug or replug is where they would break. The check runs the same on any number of displays. It has not been read on two.

## Acceptance criteria

- [ ] **Written once:** after an event, a state that breaks an invariant writes one `invariant broken <invariant> at #<n> <kind>: <detail>` line at `.fault`, with that event's index and kind. The next event with the same violation writes nothing. A violation that clears and later comes back is written again.
- [ ] **When:** the check runs after every event but `pointer`, `launched` included, before the state is written, so the line is queued before anything in the write path runs.
- [ ] **Public:** no detail of `invariantViolations()` holds a variant name or a bundle id. A variant is named by its index in its workspace.
- [ ] **No trap:** `VariantMirror(state)` on a state where two workspaces share a number does not trap and keeps the last of them as the number's owner, matching `variantDefinitions`. The check reports the state as `numbersUniqueAndInRange`.
- [ ] **No oracle prefix:** the line starts with none of the oracle's prefixes.
- [ ] **Tests, written first and seen failing:**
  - the line's text, as a pure function in `EventLogLine`;
  - the once-until-cleared rule, as a pure step: a new violation is written, an open one is not, one that cleared and returned is written again;
  - `VariantMirror` on two workspaces with one number: no trap, the last one is the owner;
  - an Engine wiring test through a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`): an Engine launched from a persisted state with a repeated workspace number writes the `numbersUniqueAndInRange` line once, at `.fault`, after `#<n> launched`, and the next event writes no second one;
  - `e2e/src/oracles/events.test.ts`: a fixture for the line, parsed as `other`.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: `Engine.state` is `private(set)`, so a test reaches a broken state through the `launched` event with a hand-built persisted state or through a test seam the Issue adds.
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut as the MVP review proposed. Cut:
  - **P2-58** (two windows that share a binding) and **P2-79** (a waiting place with no end) as Engine checks of their own: both "never", and P2-79 can only happen within one run. P2-58's `Observed.swift:163` is not a binding dictionary;
  - **splitting `InvariantViolation`** into ids and names: the details now hold ids only;
  - **the 13 per-rule Engine tests:** `InvariantTests` already covers each rule;
  - **the 1 ms timing test:** `swift test` is a debug build with parallel suites, the wrong build to time, and it could flake. Record one release-build number in the review instead, if wanted;
  - **the narrower trigger** (only after display changes, a launch and deleting commands): not needed at this cost;
  - **the separate hook after `launched`:** `launched` goes through `process` like any event.
- 2026-12-03: The block on 03 was soft (the line parses as `other`, and the oracle reads no level) and was dropped. Making e2e FAIL on `invariant broken`, so every live run checks the invariants, would make it hard; that is a follow-up, not this Issue. Land after 07, in number order: both add a line in `Engine.process`.
- 2026-12-03: No `E2E:` line: no scenario breaks an invariant, so a run proves only that the oracle still parses. The section 8 line was `E2E: quick, day-02`.
