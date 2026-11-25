# Issue 04 discovery

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:95-125` (`move`): when `seatedZone` gives the placement, every return path (restore, park, parked-stays and show-all no-effect) appends `.announce("<app> went to zone <n> (seat) of <workspace name>")`. `<n>` is the zone's 1-based index in the target's layout for the current configuration (as `zone(_:on:)` counts). `move` serves both `sendFrontWindow` (hotkey, `koko send --window front`) and `sendWindow` (`koko send --window <key>`), so one change covers all. Its doc comment gets the announce (and loses the stale "the app's seat in the source goes" sentence: `moveMember` changes no seat since Issue 01).
- No Engine change: `Engine.answer` already appends every `.announce` text to `messages` after the resolver's lines (`Engine.swift:469-476`), for real and dry runs.
- Docs: `docs/spec/send-and-hotkeys.md:106,166` ("nothing is announced" goes), `docs/spec/cli.md:169,219` (`koko send` reply), `skills/koko/SKILL.md:78` area (send into a seat).

## Plan
1. Core tests first, `SeatsTests`: the hidden-target test (`:443`) expects `[.park, .announce, .activateKoko]`; the fixture A shown-target test (`:719`) expects the announce after the restore. Add a no-seat check: a send to a workspace with no seat announces nothing (existing `SendTests` already pin `[]`/no announce for unseated sends). `SendTests."sendWindow between hidden workspaces keeps the window parked"(isSeated: true)` now expects the announce.
2. Code in `move`.
3. `EngineRequestTests`: copy "koko send to a workspace another display shows says the window moved there, dry run too" with Terminal seated in zone 2 of Workspace 2 on the AW (`.seatApp`), real run and dry run: `messages == [moved line, seat line]`, the seat line once.
4. Docs.

## Prior art
- `work/03`: announce built in core with workspace name; Engine routes it into `messages`.
- `EngineRequestTests` swap engine (`swapEngine`) and the moved-to test.

## Defaults taken
- `<app>` is the bundle id: the core keeps no app name past an observation (`Member.app` is a `BundleID`); the CLI's moved line names the app by bundle id too.
- Announce order: right after the window's move effect, before the focus or `.activateKoko` of the hotkey's send.
- During show all a seated send still announces (the placement is still the seat's zone).
- A send between hidden workspaces into a seat announces (no window effect, but the placement is the seat).

## Risks
- HUD shows the bundle id, not the app's display name (see default). Multi-display: core tests on fixture A; not hand-checked on two monitors.
