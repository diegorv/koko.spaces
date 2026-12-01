# Issue 03 discovery: apps opened before koko come back at koko's launch

Re-checked against cfcae549 (after 01 and 08). Builds on 01: `WaitingPlace` and `PlaceClock` (`WaitingPlace.swift`), `capturePlace`, `isProcessGone`, `dropPlace`, `leavePlaceAtLaunch`, `settlePlacesAtLaunch` (`WorkspaceState+WaitingPlaces.swift`), `WaitingPlaceSettings` (`Settings/WaitingPlaceSettings.swift`).

## Files that change

- `Sources/KokoCore/Workspace/RestoreBursts.swift` (new, SW-30): the transient burst type, keyed by pid and process start, holding each burst's start and the processes that get none. `package`, with a `package init`.
- `Sources/KokoCore/Workspace/WorkspaceState.swift:27-31`: `restoreBursts` beside `placeClock`; the Codable doc's transient list (`:195-200`). `CodingKeys` (`:202`) is explicit: nothing to add.
- `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:25-37`: `persistedPart` zeroes it; doc `:12-17`.
- `Sources/KokoCore/Workspace/WorkspaceState+Fill.swift` (new): the gate, the greedy match, the join with the place's member id, `recall`, the place removal, the HUD line.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`: `observe` (`:40-55`) wraps a variant that also returns the fills; `apply` (`:267-363`) fills after the `isLeftMouseDown` return (`:317`) and before the newcomer loop (`:327`), only when `!decision.allowsCrossings`, and skips filled newcomers. `Newcomer` (`:96`) widens to internal; `Decision` stays private (+Fill does not need it).
- `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:18-32`: `joinWorkspace(at:on:_:of:reusing:)`, defaulted nil.
- `Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift`: `removeFilledPlace(_:)`, with no `forgetPlacements`.
- `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`: reset `restoreBursts` beside `eligibility` (`:63`); bursts started before the drop loop (`:85-88`) from the records `isLive` re-matches (`:79-84`); fills from the observe variant (`:93`); the restore set at `:113-121` becomes `(resized ? remaining : []) ∪ (filled − activation restores)`; `.announce` appended last (`:125`). Doc `:8-49`.
- Settings: `WaitingPlaceSettings.frameTolerance` (default 8, cap 1 000), `UserSettings.fillFrameTolerance`, decode and encode in `UserSettings+Codable.swift:50-57`, `:106-107`.
- Tests: `FillAtLaunchTests.swift` (new), `SettingsCodecTests.swift:385-433` (beside the waiting place times), `RuntimeStateCodecTests.swift:166-281` (beside the focused window and place clock cases), `RelaunchTests.swift:70`, `:412`, `:435`.
- Outside **Files:** (added to it):
  - `Tests/KokoCoreTests/PlacesAtLaunchTests.swift:93` (`in the same boot a record whose process is gone becomes a waiting place`): Terminal restarted with start 5_010.6 or 0 lists windows 11 and 12, which now fill members 1 and 2. The test is about capture, so the restarted Terminal lists no window there.
  - `Tests/KokoCoreTests/RandomSequenceTests.swift:240-249` (01's check that every record is a waiting place after a reboot): a record is now waiting or filled in its own workspace. `:228` (no record survives a reboot) holds unchanged.
  - `docs/spec/parking-and-rescue.md:147` names the renamed `RelaunchTests` rescue test.
  - `Sources/KokoCore/Workspace/RestoreBursts.swift` (new type, SW-30).
- Docs: `docs/spec/persistence-and-recovery.md` `:71`, `:97`, `:105`, the settings paragraph `:135`; `docs/spec/zones-drag-and-snap.md:65`.

## Plan

1. Tests first (`FillAtLaunchTests`, settings codec, runtime state codec), red on behaviour. Commit.
2. Setting `fillFrameTolerance`. Commit.
3. `RestoreBursts`, reset and started in `relaunch`, zeroed in `persistedPart`. Commit.
4. `joinWorkspace(reusing:)`, `+Fill` (gate, match, join, recall, place removal), the observe variant, the restore set and the HUD. Commit.
5. `RelaunchTests` and `PlacesAtLaunchTests` updates; the seven relaunch tests in other files run unchanged. Docs. Targeted checks. Commit.

## Prior-art tests

`RelaunchTests` fixtures (`terminal`, `persisted`, `onWorkspace2`, `atParkPoint`, `centred`), `PlacesAtLaunchTests` (`relaunch` with `time`), `SeatsTests` Chrome fixtures, `Fixtures.arrangementA` and `TwoDisplayDesk.parkPoint` for the three-Chrome desk, `RuntimeStateCodecTests` place clock cases.

## Risks

- `assertDesk` skips a shown window on its own display unless it is in `restoringShown` (`WorkspaceState+Switch.swift:260`): every filled window goes in the set, minus the first-variant activation restores.
- A filled window of a hidden place is parked on the display it opened on by `(nil, .shown)` (`:272-278`), which runs only on that display.
- The burst is keyed by the exact pid and start of the observation's app: at launch the candidate comes from that same app, so no tolerance is needed. 04 decides lookups across observations.

## Defaults taken

- A provisional place cannot reach the launch fill: `settlePlacesAtLaunch` makes every one waiting or drops it before `observe`. The gate still checks it (04 reuses it); the launch test pins the reachable case (a same-boot provisional place whose process runs is dropped, and another process's window of the app does not take it).
- A place with no clock entry is not valid. Valid means its end is after the observation's time (`settlePlaces` drops at `end <= time`).
- `WaitingPlaceSettings.logText` stays as it is: the Issue changes neither the Engine nor the event.
- The HUD label is the app's name from the observation, else its bundle id.
