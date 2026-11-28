# 04 discovery: a preset seats each app in its zone

The Issue's Notes name every file; Issues 06, 01 and 05 moved the lines, names hold (main at bc78559).

## Files that change

- State: `Workspace/Arrangement.swift:2-37` (`seats`, and `replaceZones` remaps them by the overlap rule, so `chooseTemplate` and a hand-edited variant both keep them), `Workspace/Invariant.swift` + `WorkspaceState+Invariants.swift` (12, `seatsInTheLayout`), `RuntimeState/RuntimeStateCodec.swift:29-34` (schema 6), `WorkspaceState+DisplayChange.swift:109-120` (`seeded` keeps `last.seats`).
- Recording and seating: new `Workspace/WorkspaceState+Seats.swift` (`seatApp`, `reseat`, `seatedZone`, `seatNewcomer`, `gatherSeatedApps`); `WorkspaceState+Zone.swift:29-44` (`snap` seats, `recordsSeat: false` for a newcomer and gather so a re-seat does not reorder a list); `Drag/WorkspaceState+Pointer.swift:103-107` (free branch reseats); `WorkspaceState+Membership.swift:31-76` (`moveMember` and `cross` reseat); `WorkspaceState+Observed.swift:30-34, 233-243` (`seatsNewcomers`, effect order); `WorkspaceState+Relaunch.swift:66, 118-148` (no seating; rescue while running seats); `WorkspaceState+Send.swift:46-63`; `WorkspaceState+Activated.swift:103-119`; `WorkspaceState+Variants.swift:27-74` (seat step, `gathers`), relaunch passes `gathers: false`.
- Read model: `ReadModel/ReadModel.swift:82-105, 133` (`apps`, schema 5).
- Settings: new `Settings/VariantSeat.swift`; `Settings/VariantDefinition.swift`; `WorkspaceState+VariantDefinitions.swift` (write current config's seats, hand edit replaces seats everywhere, `cleaned` keeps them).
- Tests: new `SeatsTests`, `GatherTests`; `InvariantTests`, `RuntimeStateCodecTests`, `SettingsCodecTests`, `VariantDefinitionsTests`, `ReadModelTests`, `RandomSequenceTests` (+ `RandomEvents` if a seed needs a draw), `EngineObservingTests`, `EngineRuntimeStateTests`; expected `seats` in whole-`Arrangement` comparisons of `DropTests`, `PutInZoneTests`, `ZoneResizeTests`, `CrossingDisplaysTests` where they break.
- Docs: the seven spec files and `GLOSSARY.md` the Issue lists.

## Plan (each step test-first, one commit)

1. State + codec + invariant: `RuntimeStateCodecTests`, `InvariantTests`.
2. Recording (`seatApp`/`reseat` in snap, drop, moveMember, cross, chooseTemplate) and seating newcomers, rescue, send, bring-in, display-change seeding: `SeatsTests`; fix whole-arrangement assertions.
3. Variant change precedence and gather: `GatherTests`.
4. Read model and settings.json: `ReadModelTests`, `SettingsCodecTests`, `VariantDefinitionsTests`.
5. Engine: `EngineObservingTests`, `EngineRuntimeStateTests`. 6. `RandomSequenceTests` counters. 7. Specs and glossary.

## Prior art

- `PutInZoneTests.desk` and its drag helper; `TwoDisplayDesk` (fixture A); `VariantTests` for variant changes; `RelaunchTests` for a persisted relaunch; `RescueTests`; `SendTests`; `ActivatedTests` (bring-in while building); `DisplayChangeTests` for a plug and unplug; work/01 and work/05 for the settings round-trip shape (`accordions` is the same shape as `seats`).

## Risks and defaults

- Defaults: every "Default taken" in the Issue's Notes, as written.
- `snap` from a newcomer or gather does not call `seatApp` (the app is already seated there); calling it would move the app to the end of its zone's list and break "seat order".
- `Arrangement` keeps synthesized `Codable`, so `seats` is a required key of schema 6, always written.
- `apply`'s batch: below-bar restores, `moves`' restores, seat restores, then `moves`' parks and focus, reparks, comeback focus.
- The manual check on the owner's Mac (install, real apps, smoke script) is outside this build step.
