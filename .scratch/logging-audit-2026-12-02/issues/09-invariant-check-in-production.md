# 09: A broken state invariant is written once as a fault while it lasts

**Status:** needs-triage
**Blocked by:** 03

**What to build:** Run `WorkspaceState.invariantViolations()` in the Engine after every event that changes the persisted part of the state and after the launch, and write `invariant broken <name> [ids]` at `.fault` once for each distinct violation. A violation that has cleared and comes back is written again. Add the duplicate window binding, a waiting place with no end and a duplicate workspace number to the same report.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 09)
Decisions: D1 decided by the owner (variant names in a violation go to the private part); D7 recommended, open at triage (check after changing events and at load, `.fault` once per violation, after timing it)

## Problem and evidence

`WorkspaceState.invariantViolations()` (`Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:5`) checks 13 rules, and its only callers are in `Tests/` (for example `Tests/KokoPlatformTests/EngineTests.swift:71`). In production a broken invariant surfaces later as an unrelated symptom, because the code around it guards instead of failing:
- `WorkspaceState+Membership.swift:45, 92, 104`, `WorkspaceState+Observed.swift:450, 473-474, 555, 711-713`, `ReadModel.swift:395-414` and `SettingsWindowModel.swift:709, 783` skip an orphan window or a missing member, and read models pick "first" (P1-131);
- `Dictionary(..., uniquingKeysWith: { first, _ in first })` keeps one of two windows that share a binding (`WorkspaceState+Observed.swift:163, 170-172, 781`) (P2-58);
- a waiting place with no entry in `placeClock.validUntil` is kept forever (`WorkspaceState+WaitingPlaces.swift:167-169`) (P2-79);
- `Dictionary(uniqueKeysWithValues:)` over the workspace numbers traps when two workspaces share a number, on every state write and settings save, and a trap leaves no line (`Sources/KokoCore/RuntimeState/VariantMirror.swift:14-17`) (P2-94).

| Row | Proposed line | Level | Volume |
|---|---|---|---|
| P1-131 | `invariant broken <name> [ids]`, from `invariantViolations()`; once per distinct violation, again only after it has cleared and returned | `.fault` | should be never |
| P2-58 | `duplicate binding pid <p> cg <wid>` | `.error` | never |
| P2-79 | `place <m> has no end, kept` | `.error` | never |
| P2-94 | `Dictionary(..., uniquingKeysWith:)` in `VariantMirror.init(_:)`, so the trap becomes a violation of the number rule that the check reports | `.fault` through the check | never |

The public part holds the invariant name and ids only. Three rules put a variant name in the violation's `detail` (invariants 11, 12 and 13, `WorkspaceState+Invariants.swift:145, 149, 159, 191`); that name goes to the private part, so `InvariantViolation` keeps its ids and its names apart. The lines do not start with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`.

Where the check runs (section 6.4): in `Engine.process` after `persist(after:from:)` (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:39`), when `runtimeStateChange(to:)` is `.other`, and after the `launched` event. It skips `pointer` moves and observations that change nothing, the hot path. The cost is one walk over the state per changing event. It has never been timed on a large desk. If it costs more than 1 ms, the check runs only after display changes, a launch and the commands that delete or move workspaces.

## Acceptance criteria

- [ ] After a changing event, a state that breaks one of the 13 invariants writes `invariant broken <name> [ids]` at `.fault`, and the next event with the same violation writes nothing. When the violation has cleared and then comes back, it is written again. A violation is told apart by its invariant and its public ids.
- [ ] The check runs after the `launched` event, and not for `pointer` moves or events with `RuntimeStateChange.none`.
- [ ] The duplicate binding (P2-58) and the waiting place with no end (P2-79) are reported through the same once-until-cleared rule at `.error`. They are checks of the Engine, not new numbered invariants.
- [ ] `VariantMirror(state)` no longer traps on two workspaces with one number, and the check reports it as a violation of `numbersUniqueAndInRange`.
- [ ] The public part of each line holds no workspace, variant or profile name. A variant name in a violation is in the private part.
- [ ] The check costs under 1 ms on the largest fixture desk, measured in a test on a state built for it (3 displays, 9 workspaces with 3 variants each, 200 windows), as the median of repeated runs. If the median is over 1 ms the check moves to the narrower trigger above and the test measures that path.
- [ ] Tests, written first and seen failing:
  - a state built to break each of the 13 invariants, each written once as `.fault`;
  - no repeat on the next event, and a repeat after the violation clears and returns;
  - the duplicate binding, the place with no end and the duplicate workspace number;
  - a variant name in the private part only;
  - the timing test.

E2E: quick, day-02

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: The size of the timing fixture is this Issue's choice; the report names no fixture. `Engine.state` is `private(set)`, so a test reaches a broken state through the `launched` event with a hand-built persisted state or through a test seam the Issue adds.
