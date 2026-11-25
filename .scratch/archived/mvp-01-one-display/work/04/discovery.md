# Issue 04 discovery

Builds on Issue 02 (work/02: reducer, invariants, random events, status menu model) and Issue 03 (work/03: Engine trust edges, fakes, scheduler). New files unless a line is given.

## Files
- Core `Events/Observation.swift:3-9` grows to the spec shape (CG window list, per-app answers, running pids, frontmost window, locked, mouse down, `time: Duration`), with defaults so tests stay short. New beside it: `WindowListEntry`, `ObservedApp` (bundle id, pid, process start, activation policy, `isKoko`, `answer`), `AppAnswer` (`answered([WindowCandidate])` / `notAnswering`), `ActivationPolicy`, `WindowCandidate`.
- Core `Eligibility/Eligibility.swift`: the static rule plus the record of decisions (managed ids, first-seen times), keyed by pid + CG window id. `WorkspaceState.swift:18` gains a transient `eligibility` next to `drag`.
- Core `WorkspaceState+Handle.swift:14-31`: first launch tracks every managed main-display window (key, member, free placement at its frame, left alone when the app is hidden or fullscreen). `IDCounters.swift` gains `mintMemberID`, `mintWindowKey`.
- Core `StatusMenu/StatusMenuModel.swift:74-77`: row title "Name · n windows" ("1 window").
- Platform `WindowSystem/WindowSystem.swift` (protocol, `@MainActor`, `observe(displays:time:) async -> Observation`) and `LiveWindowSystem.swift` (reports displays and time only, no apps, until Issue 05). `Scheduling/Scheduler.swift` gains `now: Duration` (fake already has it).
- Platform `Engine.swift:37-60`, `Engine+Launch.swift`, `Engine+Trust.swift:16-22`: `start()` no longer launches; the grant edge (or a first trusted reading) starts one stored launch task that observes and sends `launched` once.
- App `KokoSpacesApp.swift:17-22`: wires the window system and scheduler.
- Tests: core `EligibilityTests` (new), `FirstLaunchTests`, `StatusMenuModelTests` (row titles), `Support/{Fixtures, RandomEvents}`; platform `EngineTests`, `EngineTrustTests` (constructor), `Support/FakeWindowSystem` (new).
- `THIRD_PARTY_NOTICES.md`: AeroSpace AX dump rows transcribed into `EligibilityTests`.

## Plan (one commit per step, test first)
1. Observation shape + eligibility rule and decisions, `EligibilityTests` (table + over time).
2. First launch with windows; `FirstLaunchTests`; random events build window tables.
3. Status menu row counts.
4. Window system seam, fake, Engine launch on grant; Engine tests; app wiring.

## Prior art
`FirstLaunchTests`, `StatusMenuModelTests` (sentence names, `expectInvariantsHold`), `EngineTrustTests` (fake trust source), `RandomSequenceTests`.

## Defaults taken
- Decisions live in the state as transient data (like `drag`); first launch starts from a fresh record, so its time window is always open.
- A minimized candidate not yet managed starts no clock and is not registered, so it registers once restored (spec's eligibility section).
- A row with no members reads "Workspace 1 · 0 windows".
- AX dumps record no position settability or CG layer: rows use settable = true and AeroSpace's level mapping (normalWindow 0, alwaysOnTopWindow 3, numbers as given).
- Off-screen windows are not tracked here; rescue is Issue 12. Pruning decisions for gone windows belongs to the `observed` rule (Issue 08).
- The launch task is stored and never cancelled: a revocation during the scan still yields a valid (not answering) observation.

## Found while building
- `Engine.launching` is `package` so the Engine test can await the launch task; the existing trust and order tests now send `launched` themselves.
- The Engine test and its source landed in one commit (compile dependency); two mutations (no launch on grant, launch before grant) each fail it.

## Risks
- `LiveWindowSystem` reports no windows, so the real menu shows "0 windows" until Issue 05.
