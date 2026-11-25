# Issue 04 discovery: a switch naming a display that is not connected does nothing

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`: `.switchTo` (:76), `.switchToNumber` (:78) and `.createWorkspace` (:98) take `connected(display) ?? targetDisplay`. New rule: a nil display means `targetDisplay`; a named one must be connected, else no effects (a private helper next to `connected(_:)` :161, e.g. `display(named:)` returning `display.map(connected) ?? targetDisplay`). `.focusDisplay` (:94) already does nothing for a gone display. `.delete` (:149-151) keeps its fallback.
- `Sources/KokoCore/Events/Event.swift`: doc comments of `switchTo` (:21-25), `switchToNumber` (:26-30), `createWorkspace` (:59-65).
- `Sources/KokoPlatform/Engine/EventLogLine.swift` `processed` (:37-48): takes the connected displays; a switch or focus-display naming one that is not connected says `not connected` after its display key, so the Engine's one line per event names the display and why nothing changed. `Engine.swift:375` passes `before.displays`.
- Tests: `FocusedDisplaySwitchTests` (:259-274 rewritten: gone changes nothing; `switchTo` and `switchToNumber` both), `NewWorkspaceTests` (:513-525 split: nil uses the target display, gone changes nothing), `EventLogLineTests` (every `processed` call gets the displays; a new case for `not connected`), `EngineEveryDisplayTests` (a `koko://switch?number=3&display=GONE%230` URL, parsed by `SwitchURL`, changes nothing on the Engine: state, revision and window calls).
- Docs: `docs/spec/bar-bridge.md:103` and its evidence (:105), `docs/spec/switching-and-show-all.md:34` and evidence (:44), `docs/spec/cli.md:622` ("the core's silent fallback"), `docs/spec/displays.md:221` if it names the fallback (it does not; checked).

## Plan

1. Red: rewrite the core tests (switch, switch-to-number, createWorkspace); see them fail. Green: the Handle change and the Event docs.
2. Red: EventLogLine test for `not connected`, Engine URL test. Green: `processed` gets the displays; Engine passes them.
3. Docs.
4. Targeted checks: typecheck + lint; `FocusedDisplaySwitchTests`, `NewWorkspaceTests`, `EventLogLineTests`, `EngineEveryDisplayTests`, `SwitchURLTests`, `RandomSequenceTests` and `EngineRandomSequenceTests` (they draw gone displays for switches).

## Prior art

- `FocusDisplayTests."focusDisplay on a display that is not connected changes nothing"` (Issue 03): the same rule for `focusDisplay`.
- `EngineEveryDisplayTests."a mouse-down on the other display then a switch URL without a display switches that display alone"`: a URL parsed with `SwitchURL` and sent to the Engine.

## Audit (`grep -n "connected(" Sources/KokoCore/Workspace`)

- `switchTo`, `switchToNumber`: the rule (the Issue).
- `createWorkspace`: the rule. Only `koko new` sends it, with a display the resolver checked in the same loop step; a named display is never "the focused one" (Issue 01's `--display focused`).
- `focusDisplay`: already does nothing.
- `delete`: keeps the fallback. The alert's Delete was confirmed for a named workspace; its display only picks where a hidden workspace's windows go. Doing nothing would make a confirmed Delete do nothing after an unplug while the alert is open. One line for Comments.

## Risks

- Random sequence guard counters (switches that left other displays alone) may count fewer switches: the gone draws now change nothing.

## Defaults taken

- A malformed `display=` value stays "no display" (`SwitchURL.display` gives nil): the Issue names only a display that is not connected.
- No separate log line: the Engine's `processed` line already names the event's display; it gains `not connected`, so one line per event holds.
