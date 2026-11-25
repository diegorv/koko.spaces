# Issue 03 discovery: koko state reads the live desk with a revision

## Files that change
- `Sources/KokoCore/ReadModel/ReadModel.swift:8-221`: schema 6. Top level gains `source`, `revision`, `pid`, `ready`, `trust`, `focusedDisplay`, `showingAll` (`CodingKeys` :151, `encode` :208); `Display` (:19) gains `name`; `Window` (:46) gains `key`, `leftAlone`, `windowID`, `pid`; `Zone` (:82) gains `number`; `Workspace` (:116) gains `variants` (new nested `Variant`, `VariantZone`). Init (:156) gains `live: ReadModelLiveInputs? = nil`. `revisionKey(of:)` (:200) also zeroes every binding, so `windowID`/`pid` stay out of the key.
- New `Sources/KokoCore/ReadModel/ReadModelLiveInputs.swift`: `revision`, `pid`, `trust`, `displayNames`.
- `Sources/KokoCore/Command/CommandRequest.swift`: `.state`. `CommandReply.swift`: `Ping` gains `revision`; new outcome `.state(String)` (the `encoded()` text in a `state` field). `CommandErrorCode.swift`: `shutting_down` and `refused` (exit 4). `CommandTransportResult.swift:17`: `.state` exits 0. `CommandParser.swift:24-31`: `["state"]` becomes `.socket(.state)`, `["state", "--offline"]` is `.offline(.state)`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:45-91`: `.socket(.state)` asks; `.notRunning` reads the file and adds the stderr line on success only; `.state(text)` prints `text + "\n"`; help text.
- New `Sources/KokoPlatform/Engine/Engine+ReadModel.swift`: `readModel()` (a `read` that builds the model with live inputs, trust read inside the closure) and `reply(to:app:)`, the socket handler for `ping` and `state` (nil read -> `shutting_down`). The handler moves here from `KokoSpacesApp.swift:88-95` so Engine tests reach it.
- `Sources/KokoPlatform/Engine/Engine.swift:59-208`: stored `displayNames` closure, injected through `init` (default `[:]`).
- `Sources/KokoSpaces/KokoSpacesApp.swift:51-95`: pass `LiveDisplayProvider.names`; handler calls `engine.reply(to:app:)`.
- Tests: `ReadModelTests` (7 new, 2 exact-JSON updates), `KokoCommandTests` (4 new, fallback line in the first test, `ask` never called in help/usage, `state --json`/`state --offline extra` usage rows, ping line), `CommandReplyTests` (ping line), `EngineRequestTests` (3 new), `LiveCommandSocketTests` (1 new, `ping(...revision:)` stubs).
- Docs: `docs/spec/koko-state.md`, `docs/spec/README.md:63`, `docs/spec/cli.md`, `GLOSSARY.md` Read model.

## Plan
1. ReadModel schema 6 + live inputs (tests first, exact JSON) -> verify: `scripts/test-file.sh Tests/KokoCoreTests/ReadModelTests.swift`.
2. Wire: request `state`, reply `state` + ping `revision`, error codes -> verify: CommandReplyTests, CommandRequestTests.
3. KokoCommand live/fallback/offline + help -> verify: KokoCommandTests.
4. Engine `readModel()` + `reply(to:app:)`, app wiring -> verify: EngineRequestTests, LiveCommandSocketTests, EngineBarSnapshotTests, BarSnapshotTests.
5. Docs; typecheck + lint.

## Prior art
- Issue 02 (`work/02`): `launchedEngine()`, `read { }`, Gate cases in `EngineRequestTests.swift:52-63,265-310`. Socket test helpers `LiveCommandSocketTests.swift:14-34`.

## Risks
- The revision key now holds variants, `showingAll`, `leftAlone`, window keys and zone numbers: any Engine test that pins a revision count could move. Guard suites are run.
- The state reply can be tens of KiB on one line; the client reads to the newline in 4 KiB chunks, no cap.

## Defaults taken
- An encode failure on the server answers `refused` (exit 4) with the encoder's message, mirroring the file path's "cannot encode the read model".
- The state reply carries no `revision` key of its own: the revision is inside the model.
- The version-mismatch warning on stderr also applies to the live `state`; stdout stays pure JSON.
