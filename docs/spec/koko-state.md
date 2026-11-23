# koko state

`koko state` is a command-line tool that prints koko's desk as JSON for agents and scripts: the displays and the workspace each one shows, and the workspaces with their windows, zones and variants. It asks the running app first, reads the runtime state file when koko is not running, and never changes anything. Its output has its own versioned shape, so the runtime state can change without breaking readers. The runtime state file itself is in [Persistence and recovery](persistence-and-recovery.md); the bar's own snapshot, a different file with a different shape, is in [Bar bridge](bar-bridge.md).

## Behaviors

### What it prints

`core` · `tested`

`koko state` prints pretty-printed JSON with sorted keys and a trailing newline, the same layout from both sources (see the next behavior). It always has these top-level keys:

- `schemaVersion`: always `6`. Version 5 had none of `source`, `revision`, `pid`, `ready`, `trust`, `focusedDisplay` and `showingAll`, no `key`, `leftAlone`, `windowID` or `pid` on windows, no `number` on zones, no `name` on displays and no `variants` on workspaces. Version 4 had no `apps` on zones. Version 3 had no `accordion` on zones. Version 1 had a top-level `activeWorkspace` (the main display's workspace) in place of `displays`, and no `display` on windows and zones. Version 2 listed a workspace's zones display by display, each zone's `display` naming the display whose layout it came from.
- `source`: `"live"` when the running app answered, `"file"` when the output comes from `state.json`.
- `revision`: the running app's revision token, `"<pid>:<n>"` (see [koko CLI](cli.md)); `null` from the file.
- `pid`: the app's process id; `null` from the file.
- `ready`: `true` once koko's first launch has given it its workspaces (`state.isLaunched`), from both sources.
- `trust`: `"trusted"`, `"untrusted"` or `"revoked"`; `null` from the file.
- `focusedDisplay`: the key of the display a hotkey would act on (`WorkspaceState.targetDisplay`: the focused display, else the main display); `null` from the file, since koko never saves the focused display.
- `showingAll`: `true` while the desk is in show all, from both sources.
- `displays`: one object per connected display, the main display first, then the others by frame (x, then y), the same order as the bar snapshot's `displays`; an empty array before koko's first launch. Each has exactly `id` (the display's key, `<uuid>#<index>`, as `koko://switch`'s `display=` takes it), `isMain`, `frame` and `visibleFrame` (each `{x, y, width, height}` in points, origin at the main display's top-left, y growing downward; the visible frame leaves out the menu bar and the Dock), `activeWorkspace` (the **id**, not the number, of the workspace the display shows, or `null` when it shows none) and `name` (the name macOS gives the display, from the running app only; `null` from the file or when macOS gives none).
- `workspaces`: one object per workspace, in koko's order (by number, then creation; unnumbered workspaces last), each with exactly `id`, `number` (`null` for an unnumbered workspace), `name`, `windows`, `zones` and `variants`.

Each window has exactly `key` (the window key's raw value, stable while koko tracks the window, across native-tab swaps too), `app` (the name macOS shows for the app, or `null` when it cannot be found), `bundleId`, `display` (the key of the display the window is shown on, or was last shown on while parked), `title` (the last non-empty title koko saw, or `null` before any), `placement` (`"zone"`, `"free"`, or `null` when the workspace has no placement for it in the current display configuration), `zone` (the zone's id for a zone placement, else `null`), `leftAlone` (koko leaves the window where it is), and `windowID` and `pid` (the CoreGraphics window id and the app's pid of the window's live binding, so a script can join it to the windows macOS lists; from the file they are the binding koko last saw, which a relaunched app or a reboot makes stale). Windows are listed in the order they joined the workspace (member id), and only members with a tracked window appear. `zones` lists the zones of the workspace's one layout for the current display configuration, in layout order, each as `accordion` (`"horizontal"` or `"vertical"` for an accordion zone, `null` for an ordinary one), `apps` (the bundle ids of the apps seated in the zone, in seat order, an empty array when it seats none; see [Seats](build-mode-and-templates.md#seats-which-app-goes-in-which-zone)), `display` (the key of the display showing the workspace, or `null` for a hidden workspace), `id`, `number` (the zone's 1-based position in layout order, the n of ⌃⌥⌘F-n; every template apply mints new zone ids, so the number is what selects a zone), `x`, `y`, `width` and `height`, fractions of the visible frame of the display that shows the workspace, with the origin top-left. `variants` lists the workspace's variants in order, each as `active` (true for the variant in use), `name`, `number` (its 1-based position) and `zones`: the variant's zones for the current display configuration in layout order, each with exactly `accordion`, `apps`, `height`, `number`, `width`, `x` and `y`, the same values a workspace zone has, and no `id` or `display`; `[]` for a variant with no layout in the current configuration. Every key is always present: a missing value is `null`, a list is always an array. Nothing of `state.json` is printed as is.

Evidence: `Sources/KokoCore/ReadModel/ReadModel.swift`, `Sources/KokoCore/ReadModel/ReadModelLiveInputs.swift`, `Sources/KokoCore/Workspace/WorkspaceState.swift:59-66`, `Sources/KokoCore/ReadModel/KokoCommand.swift` (`state`), `Sources/KokoPlatform/Apps/AppDisplayName.swift:4-20`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift` (`names()`), `ReadModelTests."two displays, a zoned and a free window, an empty and a hidden workspace encode to the exact JSON"`, `ReadModelTests."the state before the first launched event has no displays, encoded as an empty array"`, `ReadModelTests."a live read model gives source, revision, pid, ready, trust, the focused display, window keys and zone numbers"`, `ReadModelTests."a read model from the file has source file and null revision, pid, trust and focused display"`, `ReadModelTests."show all, left-alone windows and the variants are in the model and in the revision key"`, `ReadModelTests."each variant lists its zones and seated apps for the current display configuration, and none for a variant with no layout there"`, `ReadModelTests."display names are live and null from the file"`, `ReadModelTests."each window carries its CoreGraphics window id and pid, from both sources, outside the revision key"`, `ReadModelTests."zones carry their 1-based number in layout order"`, `KokoCommandTests."koko state prints the read model of the state file, decoded with the runtime state's codec"`

### It asks the running app first, and reads the state file when koko is not running

`core` · `tested`

`koko state` asks the running app over the command socket ([koko CLI](cli.md)). The app builds the read model between two steps of its Engine's loop, so the state and the revision always match, and the tool prints the reply's text as it is, with `source: "live"`. The app answers while untrusted, revoked or before its first launch (then with `ready: false`); that is not an error, and the tool exits 0.

When there is no socket file or the connection is refused, koko is not running: the tool reads `state.json` in koko's Application Support folder (`~/Library/Application Support/dev.diegorv.koko-spaces/`, a fixed bundle id, since the tool runs outside the app bundle), decodes it with the runtime state's own codec, migrations included, prints it with `source: "file"`, and writes exactly one line on standard error: "koko: koko is not running, so this is the desk from <path> as koko last saw it". It writes that line only when the file was read and printed. `koko state --offline` reads the file without touching the socket and writes nothing on standard error when it succeeds.

When koko accepts the connection but sends no reply within 5 s, the tool prints "koko: koko is not responding" and exits 69 without reading the file, so a hung app never looks like a stale desk. A `protocol_mismatch` reply also exits 69 with no fallback, since the app is running, and koko quitting answers `shutting_down` (exit 4).

From the file the output can lag the live desk: koko writes a change of window titles alone 3 seconds late, and when koko is not running the output is the desk as koko last saw it. The help says both. The tool writes nothing.

Evidence: `Sources/KokoCLI/KokoCLI.swift`, `Sources/KokoCore/ReadModel/KokoCommand.swift` (`help`, `run`, `liveState`, `state`), `Sources/KokoCore/Command/CommandParser.swift`, `Sources/KokoPlatform/Engine/Engine+ReadModel.swift`, `KokoCommandTests."state prints the live read model when koko answers"`, `KokoCommandTests."state falls back to state.json with source file and a line on stderr when koko is not running"`, `KokoCommandTests."state --offline never asks koko"`, `KokoCommandTests."state with koko not responding exits 69 and reads no file"`, `KokoCommandTests."state with a protocol mismatch reply exits 69 and reads no file"`, `KokoCommandTests."koko state prints the read model of the state file, decoded with the runtime state's codec"`, `EngineRequestTests."a state read carries the revision perform returned and the current trust"`, `EngineRequestTests."a state read after finish gives nil and the socket answers shutting_down"`, `EngineRequestTests."state answers while untrusted with ready false"`, `LiveCommandSocketTests."state over the socket returns the engine's read model"`, `KokoCommandTests."help says the data can lag the live desk"`, `KokoCommandTests."help says that without koko running the data is the desk as koko last saw it"`

### Errors, help and the exit status

`corner case` · `tested`

The exit status is 0 when the JSON is printed. It is 1, with a message on standard error that names the file and no fallback line, when koko is not running (or with `--offline`) and there is no state file ("koko: no runtime state at …; koko has not run yet"), when it cannot be read ("koko: cannot read …"), or when it does not decode ("koko: cannot decode …"). `koko --help`, `-h`, `help`, `koko state --help` and `koko state -h` print the help on standard output, exit 0 and do not read the file. None of these asks the running app. `koko` with no arguments prints the help on standard error and exits 2; unknown arguments print "koko: unknown arguments: …" and the help on standard error and exit 2, among them `koko state extra`, `koko state --offline extra` and `koko state --json` (the output is always JSON). It is 4 when koko is shutting down, and 69 when koko does not answer within 5 s or speaks another protocol (see above).

Evidence: `Sources/KokoCore/ReadModel/KokoCommand.swift`, `Sources/KokoCore/Command/CommandErrorCode.swift`, `Sources/KokoCLI/KokoCLI.swift`, `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"`, `KokoCommandTests."a missing state file exits non-zero with a message naming the path"`, `KokoCommandTests."an undecodable state file exits non-zero with a message naming the path"`, `KokoCommandTests."a state file that cannot be read exits non-zero with a message naming the path"`, `KokoCommandTests."help prints on standard output without reading the state file"`, `KokoCommandTests."a usage error exits 2 with the help on standard error"`

### Where the tool is installed

`core` · `untested`

The package has a `koko` executable product. `scripts/bundle.sh` builds it in release mode and puts it next to the app's executable, at `koko.spaces.app/Contents/MacOS/koko`. `scripts/install.sh` signs it before the app that contains it and links `~/.local/bin/koko` to the installed copy. If `~/.local/bin/koko` exists and is not a link, it is left alone and a warning says koko is not linked; if `~/.local/bin` is not on `PATH`, a warning says so. A plain `swift build` also builds it under `.build/`.

Evidence: `Package.swift:13-16`, `:36-40`, `scripts/bundle.sh:11`, `:19`, `:22`, `scripts/install.sh:3`, `:16-17`, `:35`, `:70-80`. The scripts have no test, and no run of the installed `koko state` is recorded in Issue 15's Comments.

## Not covered

- Changing anything from the command line: switching, sending, creating or deleting workspaces. (Why: `.scratch/cli-evolution/` Issue 04 and later.)
- Where each window is on screen, whether it is shown or parked, which window has focus, build mode, the settings or the hotkeys. None of it is in the output. The focused display, show all, the left-alone mark and the variants are printed. (Why: Issue 15 asked for workspaces, windows, zones and placements only; MVP 03 Issue 11 added the displays, and cli-evolution Issue 03 what an agent needs to act on the desk.)
- A notification when the output would change. The tool has none of its own; the bar bridge's `deskChanged` notification follows only the changes the bar snapshot holds (see [Bar bridge](bar-bridge.md)).
- The bundle id as the app name when the app cannot be found, as the bar snapshot does. `app` is `null` instead.

## Multiple displays

- `displays` lists every connected display with the workspace it shows, and each window and zone names its display. Windows on every display are tracked, so a window on another display appears in the workspace that display shows. A workspace's zones are its one layout, each naming the display that shows the workspace (`null` while it is hidden). Core-tested on two displays showing different workspaces, with a window and a zone on the second display and a hidden workspace with a zone (`ReadModelTests`). Not yet hand-checked: the owner runs `command koko state` with the MacBook and the AW2724HF in arrangement A after installing MVP 03 Issue 11. With the lid closed `displays` holds the AW2724HF alone, read from the code only.
- Each zone's `accordion` is the mark of the zone in the layout of the workspace, whichever display shows it (`ReadModelTests`, a vertical zone on the main fixture). Multiple displays: core-tested on fixture A (the AW2724HF and the MacBook both, a switch across, the AW2724HF unplugged) and Engine-tested on fixture A; to be hand-checked on arrangement A by the daily-workflow-gaps Issue 05 manual check, not recorded yet; arrangement B, the lid closed and three displays not checked by hand.
- Each zone's `apps` are the seats of the workspace's arrangement in use, whichever display shows it (`ReadModelTests`, on two displays). Not hand-checked: the daily-workflow-gaps Issue 04 manual check reads them on arrangement A.
- `focusedDisplay` is the display a hotkey would act on, and `--display focused` (cli-evolution Issue 04) resolves to the same display. Core-tested on fixture A with the focus on the AW2724HF (`ReadModelTests`), and Engine-tested on the one-display fixture of `EngineRequestTests` (it equals `state.targetDisplay`). To be hand-checked on arrangement A by cli-evolution Issue 03's manual check, not recorded yet. Arrangement B, the lid closed and three displays are not tested.
- `displays[].name` comes from `LiveDisplayProvider.names()` in the running app, as the Settings window's display names do. Core-tested with a name for the MacBook and none for the AW2724HF; the live names are not tested.
- A window's `placement`, the `zones` and each variant's `zones` are those of the current display configuration in the file; the arrangements koko keeps for other configurations are not printed. Not tested with more than one configuration.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| `6` | `schemaVersion` of the output | `Sources/KokoCore/ReadModel/ReadModel.swift` (`currentSchemaVersion`) |
| Pretty-printed, sorted keys | JSON formatting | `Sources/KokoCore/ReadModel/ReadModel.swift` (`encoded()`) |
| 5 s | How long `koko state` waits for the running app's reply before exit 69 | `LiveCommandSocketClient.init` (`timeout`) |
| 0, 1, 2, 4, 69 | Exit status: printed; no file, unreadable or undecodable; usage; shutting down; not responding or protocol mismatch | `Sources/KokoCore/ReadModel/KokoCommand.swift`, `Sources/KokoCore/Command/CommandTransportResult.swift`, `Sources/KokoCore/Command/CommandErrorCode.swift` |
| `dev.diegorv.koko-spaces` | Folder the tool reads `state.json` from | `Sources/KokoCLI/KokoCLI.swift:12` |
| `~/.local/bin/koko` | Where `scripts/install.sh` links the tool | `scripts/install.sh:16-17` |

## Divergences

- None found. Issue 15's projection, missing-file exit, help text and install wiring match the code.

## Open points

- No run of the installed tool, through the `~/.local/bin/koko` link, is recorded; the scripts are checked only by reading them.
- The tool decodes `state.json` while koko may be writing it. koko replaces the file atomically, so a read sees the old or the new file, never half of one; this is read from the code (`Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:28-31`), not tested from the tool's side.
