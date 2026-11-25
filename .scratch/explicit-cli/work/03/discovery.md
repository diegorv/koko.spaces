# Issue 03 discovery: koko switch refuses a workspace shown elsewhere; koko focus-display

The `switch` refusal is resolver-only; `focus-display` copies `koko focus` end to end (parser, request, resolver, Engine, random runs). The doc/skill/e2e work follows `work/01` and `work/02`.

## Files that change

- `Sources/KokoCore/Command/CommandResolver.swift`: `resolveSwitch` (:52-75): when `display(otherThan:showing:)` is non-nil, refuse with `"\(workspace.name) is shown on \(Y name); use koko move-workspace or koko swap to bring it to \(X name), or koko focus-display \(Y key) to go there"`. A display's name is `Display.name ?? key`, as `moveWorkspaceToDisplay`'s announce (`WorkspaceState+MoveWorkspace.swift:65`). New `resolveFocusDisplay(display:in:)`: `display(_:in:)`, then `[.focusDisplay(id)]`, `isFocusOnly: true`. `CommandResolution.isFocusOnly` doc (:7-9).
- `Sources/KokoCore/Events/Event.swift`: `case focusDisplay(DisplayID)`. `WorkspaceState+Handle.swift` (:91): `connected(display).map { focusDisplay(on:) }`. Rule in `WorkspaceState+Switch.swift`, next to `focusEffect(on:)` (:329): `focusedDisplay = display; return focusEffect(on: display)`.
- `Sources/KokoCore/Command/CommandRequest.swift`: `case focusDisplay(display: String, isDryRun:, ifRevision:)`, `Command.focusDisplay = "focus-display"`, decode/encode (`display` key).
- `Sources/KokoCore/Command/CommandParser.swift`: `"focus-display"` (:41) to `parseFocusDisplay`, shaped like `parseFocus` (:196): one operand, which is the selector; `--display` is an unknown option.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (:61): a new case. `EventLogLine.swift` `kind`: `focusDisplay <key>`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift` `help`: a usage line, the `switch` paragraph (:64-72), the `move-workspace` paragraph's "focusOnly is false" stays, a new focus-display paragraph.
- Tests: `CommandResolverTests` (:145 changes to the refusal; new focus-display cases), `EngineRequestTests` (:589, :609 change; refusal with and without dry run; focus-display reply), `CommandParserTests`, `CommandRequestTests`, `KokoCommandTests`, `EventLogLineTests`, new core `FocusDisplayTests`; `RandomEvents` + `RandomSequenceTests` (exhaustive switches, guard counter); `RandomEngineRun` + `EngineRandomSequenceTests`.
- Docs: `docs/spec/cli.md` (index table, `koko switch` :66-92, new `koko focus-display` section, reply :610-612, multiple displays :736, the skill line :704), `docs/spec/switching-and-show-all.md` (:70-76), `skills/koko/SKILL.md` (:59, :62, :136), e2e `drivers/koko.ts` (`contractCommands`, `focusDisplay`), `koko.test.ts` help fixture and arg row.

## Plan

1. Red/green: resolver refusal for `switch` (CommandResolverTests), then Engine tests (refused, dry run too, no event, exit 4).
2. Core: `Event.focusDisplay` + rule + `FocusDisplayTests` (normal, show all, build mode: only `focusedDisplay` changes; a gone display does nothing). EventLogLine + test. Random sequences.
3. CLI: request + encoding test, parser + tests, resolver + tests, Engine case + tests, RandomEngineRun.
4. Help + KokoCommandTests; docs, skill, e2e driver and its test.
5. Targeted checks: typecheck + lint, every test file touched, e2e `koko.test.ts`, e2e typecheck.

## Prior art

- `koko focus` throughout (`parseFocus`, `resolveFocus`, `EngineRequestTests` "koko focus …", `FocusWindowTests`, `windowFocus`/`byWindowKey` random draws).
- `EngineRequestTests."koko swap of a hidden workspace is refused and names move-workspace"` (refusal with and without dry run, nothing called, exit 4), `namedA` for display names.

## Risks

- The hotkey/menu/URL focus-only branch in `switchDesk` stays; only the CLI resolver refuses.
- New random draws come from their own generator (no extra draws on `generator`, `hotkeys`, `escapes` or `rng`), but a step that returns the new event still changes what follows it; guard counters must stay above 0.

## Defaults taken

- "Y selector" in the refusal is Y's key (unambiguous; names can repeat or be missing). The names use `Display.name`, else the key.
- `focus-display` keeps `desktopClickDisplay` as it is (the Issue: "nothing but the focus changes").
- `focus-display` to the display that already has the focus still sends the event: the front window is focused again.
- The resolver refuses before the hotkey path's mode endings, so a refused switch also leaves show all and build mode on.
