# Issue 02 discovery

No `spec.md` exists for this feature; the Issue, ADR-0017 and `work/01/` are the sources. This repeats Issue 01's rule (`work/01/discovery.md`); what differs is the entry point (the CLI) and the pointer (never moves).

## Code that changes

- `Sources/KokoCore/Command/CommandParser.swift:109`: drop `switch needs --display`; the header doc (:6-15) stops listing `switch` among the commands that require it.
- `Sources/KokoCore/Command/CommandResolver.swift:61-101` `resolveSwitch`: with `display == nil`, resolve the workspace only (show all still refused first), no `refused` for a workspace another display shows, event `.switchToOwnDisplay(id)`; the reply's `display` is the display that shows it, else `state.ownDisplay(of:)` (Switch.swift:66). A named display keeps today's path.
- `Sources/KokoCore/Events/Event.swift:25-31`: new case `switchToOwnDisplay(WorkspaceID)`, `koko switch` with no display. A new event rather than `switchToNumber(n, nil)`, because the CLI also names unnumbered workspaces and must not move the pointer.
- `WorkspaceState+Handle.swift:97-103`: route it to `switchToOwnDisplay(_:movesPointer: false)`.
- `WorkspaceState+Switch.swift:41-58` `switchToOwnDisplay(_:)`: a `movesPointer` parameter (true for pills/⌃⌥⌘N). With false, the shown case calls `switchDesk(to:on: target)` (switchTo adds its own pointer move) and the hidden case skips `pointerMove`.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:60, :119, :192`: the new case (default level, a switch, name `switchToOwnDisplay <id>`). `Tests/KokoCoreTests/RandomSequenceTests.swift:426, :675`: exhaustive switches get the case.
- `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:148-168` switch page (usage `[--display <display>]`, the rule, no pointer move); :578-581 prefer page ("koko switch never reads it" becomes false).
- Docs: `docs/spec/cli.md` (index :15, `koko switch` :84-112, multi-display :925-926), `docs/spec/switching-and-show-all.md` :34, :50, :84, :86, :285, `docs/spec/displays.md` :105, `skills/koko/SKILL.md` :39, :69, :79, :108, manual check 24 (CLI steps), GLOSSARY.md:162 ("Every other switch ignores it"), ADR-0017 status line (a note that Issue 02 extends it to the CLI).

## Tests

- Parser (first, failing): `CommandParserTests` — `switch 3` alone, with `--dry-run`, `--if-rev`, `--json` parse to `display: nil`; `["switch","2"]` leaves the `displayScoped` usage list (:1002).
- Core: new MARK in `PreferredDisplaySwitchTests` (prior art: its own `desk()`, `click`, `expectPointerMove`) sending `.switchToOwnDisplay`: hidden 3 preferring the AW2724HF with the MacBook focused → AW2724HF, no pointer move; 2 shown on the other display → no window moves, focus there, no pointer move; `pointerFollowsDisplay` on: CLI none, `.switchToNumber(n, nil)` does.
- Resolver: `CommandResolverTests` cases that pass `display: nil` meaning focused (:64, :128, :143, :173) pass `"focused"`; new cases for nil (hidden → own display, shown elsewhere → no refusal, unnumbered by name). The refusal test (:195) names `"main"`; as built it also runs with `"focused"`.
- Help: `KokoCommandHelpTests` :73 drops `switch` from "--display is required"; :133 prefer constraint text changes.
- Engine tests with `switching("1")`/`("3")` and no display (EngineRequestTests :676, :790, :809, :826, :845) now go through the new path, and hold (empty hidden 3 → main display, the MacBook).
- As built, also: `EngineEveryDisplayTests` "koko switch with no display to the workspace the other display shows gives it the keyboard, not the pointer" (that Engine runs no loop, so the test resolves and processes the events itself), and an `EventLogLineTests` line for `switchToOwnDisplay`.

## Risks

- Hidden workspace with no main display known: `ownDisplay` is nil and the event changes nothing; the reply then has `display: null`. Not handled further (macOS always has a main display while one is connected).
- Multi-display behaviour is core- and resolver-tested only; not hand-checked.

## Defaults taken

- Event name `switchToOwnDisplay(WorkspaceID)`; the random-event generator does not send it (keeps every seed's sequence).
- A shown workspace: as Issue 01, the switch acts on the target display (ends its build mode like any switch of it), reply `focusOnly: false`.
