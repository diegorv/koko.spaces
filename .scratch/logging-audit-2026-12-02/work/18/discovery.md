# 18 discovery: the tap's re-enable, hotkey recording, a refused combination and the drop's highlight

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at eb97bf0a. The drop part repeats `work/25` (pure `DragLines` texts on built states, literal e2e fixtures copied from the Swift tests); only the fields differ.

## Files that change

- `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:84-87`: `handle` becomes `package` (the seam); the disable case writes `mouse tap disabled by <timeout|user input>; re-enabled` at `.error` through `eventLog`, then re-enables the tap when there is one.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:261-268`: begin/end write `hotkeys off: recording` / `hotkeys on: recording ended` at notice in category `hotkeys` (`eventLog.with(.hotkeys)`), only when `isRecordingHotkey` changes.
- `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:40-59`: the refusal reads `Hotkey <code> modifiers <⌃⌥⌘⇧|none> not registered: status <s>`. A `package` init parameter takes the `RegisterEventHotKey` call (default: the real one) so a test can build a registry that refuses.
- `Sources/KokoPlatform/Hotkeys/Hotkey.swift`: `modifierSymbols`, the ⌃⌥⌘⇧ symbols through `KeyCombination.Modifiers.symbols`.
- `Sources/KokoPlatform/Engine/DragLines.swift:48-109`: every drop line adds `highlight <zone|none> zones <n>` (before ` -> `; appended after `; ` on the `.error` line); `dividers moved` adds `layout [<id>:x,y,w,h …] -> […]`, fractions rounded to 3 decimals (`%g`).
- Tests: `LiveMouseTapTests` (temp-folder `EventLogFile`, both disable types), `EngineHotkeyTests` (recording lines, prior art `EngineDispatchTests.records(in:)` `:92`), new `CarbonHotkeyRegistryTests` (refusing register call, ⌃⌥⌘1 vs ⌃⌥⌘⇧1), `DragLinesTests` (texts updated, highlight/zones/layout cases), `EngineDispatchTests:1125,1156` (drop texts).
- `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`: drop fixtures updated; tap, recording and refusal lines as literal fixtures parsed as `other`.
- Docs: `docs/spec/persistence-and-recovery.md:255` (drop fields, plus one bullet for the tap, recording and refusal lines), `docs/spec/zones-drag-and-snap.md:183` (the re-enable now has a line and a test).

## Defaults taken

- `zones <n>`: zones of the layout of the workspace shown on the display under the cursor, in the state before the drop with the up's follow done (where the highlight is read); 0 with no display or no layout. Highlight: the moving drag's zone; `none` for a resize or no highlight.
- The tap line is written even with no tap (the seam is called on an unstarted tap); not rate-limited (the Issue does not ask).
- The recording lines are written once per change, so a second begin without an end writes nothing.
- Combination stays public (Issue's decision).

## Risks

- `InstallEventHandler` on the application target runs in the test process; it registers no global hotkey. If it fails there, the refusal test cannot reach the line.
- Multi-display: the drop fields are not hand-tested on two displays (Issue says so); the unit tests use the two-display desk of `DragLinesTests`.
