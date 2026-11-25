# Issue 01 discovery

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:12-33,69-77`: `snap(..., recordsSeat:)` becomes `snap(..., seatsApp:)` with no default; callers pass `seats || isBuilding(on: display)` (hotkey/`koko zone`, drop) or `false` (newcomer, gather). New `isBuilding(on:)`: `desk.view == .building && desk.buildDisplay == display`.
- `WorkspaceState+Membership.swift:51,82`: `moveMember` and the same-workspace crossing drop their `reseat` calls (send, crossing, ⌘Tab bring-in, gather).
- `Drag/WorkspaceState+Pointer.swift:95,111`: snap passes the build check for `target`; the free/⇧ drop calls `reseat` only when `isBuilding(on: own.id)`.
- `WorkspaceState+Seats.swift:134,171`: callers use `seatsApp: false`; `reseat` doc updated.
- `Events/Event.swift:37,47`: `putFrontWindowInZone(Int, seats: Bool = false)`, `putWindowInZone(WindowKey, zone: Int, seats: Bool = false)`; `WorkspaceState+Handle.swift:85-92`, `EventLogLine.swift:96,99` (log text unchanged, so the e2e fixtures stay valid).
- CLI: `CommandRequest.swift:25` `.zone(number:window:seats:isDryRun:ifRevision:)`, JSON key `seat` written only when true; `CommandParser.swift:166-193` `--seat`; `CommandResolver.swift:198,258` send `seats:` and, when seating, `acted.variant` = the active variant; `Engine+ReadModel.swift:53`; `KokoCommand.swift` help.
- Panel: `BuildModePanelModel.seatsLine` (the Issue's text), rendered in `KokoSpaces/BuildModePanelView.swift`.
- Docs: `docs/spec/build-mode-and-templates.md:133-143`, `send-and-hotkeys.md:106-107,224`, `cli.md:19-20,171-221`, `skills/koko/SKILL.md:77`, `GLOSSARY.md:72` (Seat says a snap seats).

## Plan
1. Core test-first in `SeatsTests`: snap outside build mode leaves seats; in build mode on the build display seats; free drop outside build mode keeps a `koko seat` seat; send and crossing keep both workspaces' seats; `--seat` event seats outside build mode. Then the code change; re-run Seats, Gather, PutInZone, Send, CrossingDisplays, Variant, AppRules, Invariant, ReadModel, Random tests and adapt the ones that relied on implicit seats.
2. CLI: parser/request/resolver tests, then `EngineRequestTests` for `--seat` (acted.variant, seats in state) and no seat lines without it.
3. Panel line + `BuildModePanelModelTests`; docs, help; Comments in the Issue listing changed tests.

## Prior art
- `SeatsTests` helpers (`put`, `drag`, `addWorkspace2`), `PutInZoneTests`, `CommandParserTests` zone rows, `EngineRequestTests."koko zone with a window key restores…"`.

## Defaults taken
- `--seat` works with `--window front` too (`putFrontWindowInZone(n, seats: true)`), so both `koko zone` forms have it.
- "Build display" = `desk.buildDisplay` while `desk.view == .building`; a snap seats when the display it snaps on is that display (a drop from the other display onto it included).
- Without `--seat` `acted.variant` stays absent and `messages` stay empty. With it, no extra message line (Issue 04 owns seat wording).
- Tests that needed a seat as setup get it from the explicit `seats: true` path (the `koko zone --seat` event) instead of the hotkey.

## Risks
- Many existing tests use ⌃⌥⌘F-n as the way to make a seat; each must be switched to an explicit seat or to build mode, without losing what it checks.
- RandomSequence `seatedJoins`/`gathers` may drop to 0 once snaps stop seating.
