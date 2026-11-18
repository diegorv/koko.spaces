# Issue 09 discovery

Builds on Issue 04 (work/04: first launch, invariants) and Issue 08 (work/08: `observe`, random world, Engine scan tests). New files unless a line is given.

## Files
- Core:
  - `Codable` on every persisted type in `Workspace/`, `Displays/`, `Zones/` (`ZoneRect` already is). Id types gain `RawRepresentable` so they encode as one number or string; payload-free enums (`DeskView`, `ClosedAppPolicy`) get `String` raw values.
  - `Workspace/WorkspaceState.swift:3-20`: `CodingKeys` without `drag` and `eligibility`; `schemaVersion` from the codec.
  - `RuntimeState/RuntimeStateCodec.swift`: encode (pretty, sorted keys), decode (`schemaVersion` first, migration steps, newer = undecodable).
  - `RuntimeState/RuntimeStateChange.swift`: none / titles only / other, comparing only the persisted part (Issue 04 comment).
  - `Events/Event.swift:3-11` gains `quit`; `WorkspaceState+Handle.swift:5-12` routes `launched(persisted)` and `quit`; `WorkspaceState+Relaunch.swift`: the two `launched(persisted)` rows.
- Platform:
  - `RuntimeState/RuntimeStateFile.swift` (protocol, SW-15), `LiveRuntimeStateFile.swift` (Application Support/<bundle id>/state.json, atomic, `.bad`).
  - `Engine/Engine.swift:21-111`: `runtimeStateFile` in `init`; `run()` writes before effects; `quit()`. `Engine+RuntimeState.swift`: load (set aside on failure), save (`@concurrent` coding), debounce, lock flush. `Engine+Launch.swift:16-20` reads the file before the observation.
  - `Launch/InstanceDetector.swift`, `LiveInstanceDetector.swift`, `SingleInstance.swift` (SW-46).
  - `Observing/LiveObservationTriggers.swift:40-62`: a scan on `com.apple.screenIsLocked`.
- App: `KokoSpacesApp.swift:8-54` loses `@main`; `KokoSpacesMain.swift` is the `@main` enum; Quit awaits `engine.quit()`; the show request opens the setup window when untrusted.
- Tests: core `RuntimeStateCodecTests`, `RelaunchTests`, `Support/RandomEvents.swift` + `RandomSequenceTests`; platform `EngineRuntimeStateTests`, `LiveRuntimeStateFileTests` (temp folder), `SingleInstanceTests`, `Support/FakeRuntimeStateFile.swift`, `Support/FakeInstanceDetector.swift`; every `Engine(` in tests gets the fake file.

## Plan (test first, one commit per step)
1. Codable + codec -> `RuntimeStateCodecTests`.
2. `launched(persisted)` same boot / other boot, `quit` -> `RelaunchTests`.
3. Random relaunch cycles -> `RandomSequenceTests`.
4. File protocol, live file, fake -> `LiveRuntimeStateFileTests`.
5. Engine load, write per event, debounce, quit, lock -> `EngineRuntimeStateTests`.
6. Single instance -> `SingleInstanceTests`; app wiring.

## Prior art
`FirstLaunchTests` (inline expected values), `ObservedTests`, `EngineTests` (`launching`, `finish` + `run`), `FakeScheduler.advance`.

## Defaults taken
- Same boot = `persisted.bootSession == bootSession`. A record matches when its pid is running with a process start within 0.5 s and the CG window list has its window id for that pid (so a not-answering app keeps its windows); then the rest is the `observed` rule (refresh, joins, lock and zero-display guards, display configuration kept as Issue 08 does).
- Other boot: every window forgotten, then the `observed` rule joins the managed main-display windows. The desk (active, view) is kept.
- A persisted state whose active workspace is missing launches as a first launch.
- `quit` before the first launch changes nothing, so nothing is written.
- Title-only = equal once every tracked window's title is cleared. Any other persisted change is written at once and cancels a pending title write. Debounce 3 s. A locked observation flushes a pending title write.
- Writes are chained, so a debounced write never lands after a newer one. A failed write is logged; koko goes on.
- Any read or decode failure sets the file aside as `state.json.bad` (replacing an older one) and launches fresh.
- The running instance, asked to show itself, opens the setup window when untrusted and only logs when trusted.

## Risks
- `RawRepresentable` structs relying on the standard library's `Codable` defaults: the codec test checks the JSON shape.
- The lock notification, the live file in Application Support and the second-copy handover are verified by hand (SW-24).

## Found while building
- `RawRepresentable` on the id types collides with their `CodingKeyRepresentable` conformances (the standard library supplies a second `init?(codingKey:)`), so each id has an explicit single-value `Codable` extension instead.
- The random world unlocks the session on a relaunch (the user is at the desk); without it one seed spent half its observations locked and swapped no tab.
- A relaunch whose observed display configuration differs from the persisted one keeps the persisted displays, as `observed` does after Issue 08; remapping is Issue 21's.
