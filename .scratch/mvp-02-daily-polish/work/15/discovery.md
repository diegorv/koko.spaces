# Issue 15 discovery

Repeats the bar bridge's pure projection (`Sources/KokoCore/BarSnapshot/BarSnapshot.swift`, `Tests/KokoCoreTests/BarSnapshotTests.swift`, exact-JSON test). What differs: its own `schemaVersion` (not `protocolVersion`), no pid/ready, windows with title and placement, zones; never written to disk; read by a new executable, not the app.

## Files that change

- `Sources/KokoCore/ReadModel/ReadModel.swift` (new): `ReadModel(state:appName:)`, pure. `schemaVersion: 1`, `activeWorkspace` (id, `null` before the first launch), `workspaces[]` in the state's order: `id`, `number` (`null` when unnumbered), `name`, `windows[]` (members with a tracked window, by member id: `app` name or `null`, `bundleId`, `title` or `null`, `placement` `"zone"`/`"free"`/`null`, `zone` id or `null`), `zones[]` (the current configuration's layouts in `state.displays` order: `id`, `x`, `y`, `width`, `height` as fractions). Own field types, so a runtime-state change never changes the output. `encoded()` with `[.prettyPrinted, .sortedKeys]`.
- `Sources/KokoCore/ReadModel/StateCommand.swift` (new): the whole command as a pure function of the arguments, the `state.json` reader closure and the app-name lookup, returning stdout, stderr and the exit status. `koko state` → JSON, 0; `--help`/`-h`/`help` → help on stdout, 0; anything else → usage on stderr, 2; missing file → message on stderr, 1; unreadable or undecodable (via `RuntimeStateCodec.decode`, migrations included) → message, 1. Nothing is written.
- `Sources/KokoCLI/KokoCLI.swift` (new): `@main`, reads `~/Library/Application Support/dev.diegorv.koko-spaces/state.json`, calls `StateCommand`, writes to stdout/stderr, exits.
- `Sources/KokoPlatform/Apps/AppDisplayName.swift` (new): the app-name lookup moved out of `Sources/KokoSpaces/KokoSpacesApp.swift:88-103`, so the app and the CLI share it; `KokoSpacesApp.swift:57` calls it.
- `Package.swift`: `KokoCLI` executable target (KokoCore, KokoPlatform) and an explicit `.executable(name: "koko")` product; KokoSpaces keeps its implicit product.
- `scripts/bundle.sh`: builds `--product koko` too and copies it to `Contents/MacOS/koko` (unsigned). `scripts/install.sh`: signs `Contents/MacOS/koko` before the app (nested code, else `--verify --strict` fails) and links it as `~/.local/bin/koko`.
- `GLOSSARY.md` (Architecture): a "Read model" entry.

## Plan

1. Test first `Tests/KokoCoreTests/ReadModelTests.swift`: exact JSON for two workspaces, a zoned and a free window, an empty workspace (plus an unnumbered one and a nil title for the nulls). Implement; commit.
2. Test first `Tests/KokoCoreTests/StateCommandTests.swift` (`@Test(arguments:)` for the argument table): prints the projection of a decoded state, missing file exits 1 with stderr, undecodable exits 1, help exits 0 and mentions the lag, unknown subcommand exits 2, help does not read the file. Implement; commit.
3. CLI target, app-name move, scripts, glossary. Run `swift build --product koko` and the binary with `HOME` pointed at a temp folder (missing file, a fixture `state.json`) and against the real file (exit status only). Targeted checks; commit.

## Defaults taken (open questions)

- Workspaces carry `id`, and `activeWorkspace` is that id: a number can be `null`, so it cannot name the active workspace alone (same choice as the bar snapshot).
- Titles are shown, not opt-in (archived CLI spec's open question): the Issue lists them.
- An unknown app name is `null`, not the bundle id (archived CLI spec: JSON null, never stand-ins).
- Placements and zones come from the current display configuration only. Multi-display: zones of several displays are listed in one array, in display order, without a display key. Not hand-tested (owner has not tested several monitors).
- Exit statuses: 1 for any state-file failure, 2 for usage.
- The lag in the help: title-only changes reach `state.json` after `Engine.titleWriteDelay` (3 s); other changes are written before effects run.
- PATH link at `~/.local/bin/koko` (already on the owner's PATH); `install.sh` warns when that folder is not on `PATH`.

## Risks

- `install.sh`/`bundle.sh` are run by a human only (signing, keychain); I check them with `sh -n` and by building the products, not by running them.
- `URL.applicationSupportDirectory` ignores `HOME` but honours `CFFIXED_USER_HOME`, which the manual missing-file and undecodable runs use.
