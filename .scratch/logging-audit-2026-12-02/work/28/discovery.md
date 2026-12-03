# 28 discovery: a gone window whose place was filled, and why a place ended

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 4b6669d1. Repeats `work/24` (pure tests on constructed states, literal e2e fixtures copied from the Swift tests); only what differs is listed.

## Files that change

- `Sources/KokoPlatform/Engine/EventChangeLines.swift`:
  - `windowLines` (`:183-196`): after the `after.waitingPlaces` lookup, before `forgotten`, look up the gone window's workspace and member in `after.workspaces`; a member held there by another window writes `window <k> gone -> filled by window <j> ws <w>`.
  - `placeLines` (`:277-296`): the last branch picks the ending: workspace absent from `after.workspaces` -> `place <m> dropped ws <w>: workspace gone`; else provisional -> `dropped ws <w>: window closed`; else `expired ws <w>`. Doc comment updated.
- `Tests/KokoPlatformTests/EventChangeLinesTests.swift`: new cases (give-back refilled by a window that moved in, newcomer joining a returned place, each place ending); the `expired` test (`:262-266`) renamed to the waiting case.
- `e2e/src/fixtures/events.ts` (`:111`, `:123`): new literals `goneFilled`, `droppedClosed`, `droppedWorkspaceGone`; the `expired` fixture points at the renamed test. `e2e/src/oracles/events.test.ts:113` already parses every `changed` fixture as `other`, so the new ones are covered by it.
- `docs/spec/persistence-and-recovery.md:251`: the window and place texts of the change-line bullet.

## Plan (tests first, each seen failing)

1. Swift tests for the `filled by` gone line and the three place endings; run, see them fail.
2. Change `windowLines` and `placeLines`; run `EventChangeLinesTests` green.
3. e2e fixtures, spec bullet; run `fixtures.test.ts`, `oracles/events.test.ts`, typecheck, lint.

## Defaults taken

- Order in `windowLines`: a place left in `after.waitingPlaces` wins over a filler (they cannot both hold the member); then the filler; then `forgotten`.
- A filler is the window holding the same member id in the same workspace after the event, read from `after.workspaces[ws].members[member].window`, not from the first-workspace `memberships` map.
- A place whose workspace is gone writes `workspace gone` whether it was provisional or waiting.

## Risks

- None found in the Engine tests: no `EngineDispatchTests` case asserts `expired` or `forgotten` (searched).
- The give-back path is read from the code, not reproduced live (as the Issue says).
