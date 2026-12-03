Lines at eb97bf0a. M2 Issue 2: one core traits switch over `Event`, read by five readers. A pure move; `kind` is not touched. Ticket 03's table test is not in the tree yet (`work/03` is empty), so re-read the readers once it lands.

## Disagrees with the spec

- The spec says no pending Issue touches this code. Two touch the lines next to the gate: log-architecture 02 (`02-a-drop-line…md:14`, it adds `handle`'s inout report, `WorkspaceState+Handle.swift:23-25`) and logging-audit 18 (`18-…md:38`, same overload); log-architecture 03 edits `isSettled` at `:71`, `:74`. The gate is `:27-32`. The text conflict is small; build after 02 and 18, and re-read `:25-32`.
- logging-audit Issue 11 is `resolved`, not pending. Issue 30 is `needs-triage` and does not touch these lines. No bug-audit Issue `ready-for-agent` names `Event.swift` or `EventLogLine`; bug-audit-2026-12-01/01 cites `Handle.swift:47-49`, which is not in this change.

## Files that change

- New `Sources/KokoCore/Events/EventTraits.swift` (SW-30): `package struct EventTraits` with its nested `LogClass` enum and the static presets.
- New `Sources/KokoCore/Events/Event+Traits.swift`: `extension Event { package var traits: EventTraits }`, one exhaustive switch over the 53 cases (`Event.swift:6-201`), no `default:` (SW-40). `Event.swift` itself is not edited.
- `EventLogLine.swift`: `level` (`:65-85`) keeps `if shownChanged || hadEffects { .default }` first (`:68`), then maps the class. `isSwitch` (`:316-334`) and `namedDisplay` (`:308-314`) go; `processed` (`:50`, `:53`) reads `event.traits`.
- `WorkspaceState+Handle.swift`: gate `:27-32` becomes `if !isLaunched, !event.traits.takenBeforeLaunch { return [] }`; `announcesShowAllEnded` (`:251-256`) goes, `:38` reads the trait. The doc at `:4-8` that lists the four events is updated.
- New `Tests/KokoCoreTests/EventTraitsTests.swift` (SW-42), only if the 03 table does not already read the traits.

## What each reader takes (read in full)

- `level`: also `shownChanged`, `displaysChanged`, `hadEffects` (`:66`). Class: `.observed` is debug unless `displaysChanged` (`:70`); `.launched, .parkLanded, .activated, .pointer` debug (`:71`); the other 47 `.default` (`:72-83`).
- `isSwitch`: `.switchTo, .switchToNumber, .switchToOwnDisplay, .switchToPrevious` (`:318`). A plain static trait.
- `namedDisplay`: a function of the payload: `switchTo(_, display:)` and `switchToNumber(_, display:)` give an optional, `focusDisplay(d)` a non-optional (`:310-311`). Not a static trait; a field computed from the event value, so the switch binds `let display`. Other display payloads (chooseTemplate, gather) are not named here.
- Gate: unlaunched takes `launched, setAccordionPadding, setWaitingPlaceSettings, setPointerFollowsDisplay` (`:29`); `default: return []` (`:30`).
- `announcesShowAllEnded`: false for `showAll, launched, observed`; `default: true` (`:253-254`). Read only after show all ended (`:38`).

```swift
package struct EventTraits: Equatable, Sendable {
    package enum LogClass: Equatable, Sendable { case kept, quiet, quietUnlessDisplaysChanged }
    package var logClass: LogClass = .kept
    package var isSwitch = false
    package var takenBeforeLaunch = false
    package var announcesShowAllEnded = true
    package var namedDisplay: DisplayID?
    static let ordinary = EventTraits()
    static let quiet = EventTraits(logClass: .quiet)
    static let setting = EventTraits(takenBeforeLaunch: true)
    static func switching(_ display: DisplayID? = nil) -> EventTraits { .init(isSwitch: true, namedDisplay: display) }
}
// launched: quiet, takenBeforeLaunch, no announce. observed: quietUnlessDisplaysChanged, no announce.
// showAll: no announce. focusDisplay(d): namedDisplay d. All else .ordinary.
```

- `LogClass` is a core enum: `OSLogType` lives in `os`, which no KokoCore file imports (grep of `import os`: none), and `EventLogRecord.Level` has no debug. `EventLogLine.level` maps `.quiet` to `.debug`, `.kept` to `.default`, the third by `displaysChanged`.

## Plan (tests first, each seen failing)

1. At the base, run `EventLogLineTests`, the 03 table and the core gate tests green.
2. Add what the table cannot see through the readers: `namedDisplay` for `focusDisplay` and for a nil display, the observed class by `displaysChanged`. `test:` commit. Seen failing by flipping one value in today's `level`, `namedDisplay`, gate list and announce list; reverted.
3. `refactor:` commit with the traits, the five readers and the doc fix. Typecheck, then `scripts/test-file.sh` on `EventLogLineTests`, `SwitchTests`, `BuildModeTests`, `RelaunchTests`, `FocusedDisplaySwitchTests`, `MembersOnEveryDisplayTests`, `RandomSequenceTests`.
4. Flip each trait of one case in the switch, see the 03 table red, revert.

## Defaults taken (open questions)

- Traits are a computed property of the event value, not a function of the case alone, because of the payload.
- `ordinary` (kept, announces, no display) is the preset for the 40-odd cases; the unusual cases are written out.
- Level mapping stays in `EventLogLine`; the trait never says debug or notice.
- No new dependency on `EventLogRecord` or `os`.

## Risks

- Folder cycle (`tmp/health.txt:253`): the two files name only `Event`, `DisplayID` (Displays) and their own types. `Event.swift:26` already uses `DisplayID`, so no new Events edge. Check with `scripts/health.sh --coupling` after.
- Defaults flip: a new Event used to be announced, kept and refused before launch by `default:`; now the switch forces a choice. Same values today.
- Show-all announcement has no test per event; only `FocusedDisplaySwitchTests:243`, `BuildModeTests:109`, `MembersOnEveryDisplayTests:409`, `EngineMenuTests:86` and the random run (`RandomSequenceTests:457`) cover it.
- Level today is tested for 8 events only (`EventLogLineTests:229-301`, `:548`); the 03 table must pin all 53 before the move.

## Out of this ticket (case lists that stay)

- Engine renumber list `Engine.swift:530-538` and profile list `:558-561` (ticket 05).
- `ActionLines.swift:55-62` (`via`, `default:`), `WorkspaceState+SwitchCheck.swift:86-98`, `WorkspaceState+FrontWindowCheck.swift:43-52`: each `default:`.
- `if case` on events: `Engine.swift:459, :474, :485, :498, :541, :566, :606, :637, :654`; `WorkspaceState+Handle.swift:41`; `EventChangeLines.swift:27-32`.
- `EventLogLine.kind` (`:234-303`) and `Event`-level `apply` (`Handle.swift:54`).
