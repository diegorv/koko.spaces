# koko state

`koko state` is a command-line tool that prints koko's desk as JSON for agents and scripts: the displays and the workspace each one shows, and the workspaces with their windows and zones. It reads the runtime state file and never changes anything. Its output has its own versioned shape, so the runtime state can change without breaking readers. The runtime state file itself is in [Persistence and recovery](persistence-and-recovery.md); the bar's own snapshot, a different file with a different shape, is in [Bar bridge](bar-bridge.md).

## Behaviors

### What it prints

`core` · `tested`

`koko state` prints pretty-printed JSON with sorted keys and a trailing newline. It always has three top-level keys:

- `schemaVersion`: always `5`. Version 4 had no `apps` on zones. Version 3 had no `accordion` on zones. Version 1 had a top-level `activeWorkspace` (the main display's workspace) in place of `displays`, and no `display` on windows and zones. Version 2 listed a workspace's zones display by display, each zone's `display` naming the display whose layout it came from.
- `displays`: one object per connected display, the main display first, then the others by frame (x, then y), the same order as the bar snapshot's `displays`; an empty array before koko's first launch. Each has exactly `id` (the display's key, `<uuid>#<index>`, as `koko://switch`'s `display=` takes it), `isMain`, `frame` and `visibleFrame` (each `{x, y, width, height}` in points, origin at the main display's top-left, y growing downward; the visible frame leaves out the menu bar and the Dock) and `activeWorkspace` (the **id**, not the number, of the workspace the display shows, or `null` when it shows none).
- `workspaces`: one object per workspace, in koko's order (by number, then creation; unnumbered workspaces last), each with exactly `id`, `number` (`null` for an unnumbered workspace), `name`, `windows` and `zones`.

Each window has exactly `app` (the name macOS shows for the app, or `null` when it cannot be found), `bundleId`, `display` (the key of the display the window is shown on, or was last shown on while parked), `title` (the last non-empty title koko saw, or `null` before any), `placement` (`"zone"`, `"free"`, or `null` when the workspace has no placement for it in the current display configuration) and `zone` (the zone's id for a zone placement, else `null`). Windows are listed in the order they joined the workspace (member id), and only members with a tracked window appear. `zones` lists the zones of the workspace's one layout for the current display configuration, in layout order, each as `accordion` (`"horizontal"` or `"vertical"` for an accordion zone, `null` for an ordinary one), `apps` (the bundle ids of the apps seated in the zone, in seat order, an empty array when it seats none; see [Seats](build-mode-and-templates.md#seats-which-app-goes-in-which-zone)), `display` (the key of the display showing the workspace, or `null` for a hidden workspace), `id`, `x`, `y`, `width` and `height`, fractions of the visible frame of the display that shows the workspace, with the origin top-left. Every key is always present: a missing value is `null`, a list is always an array. Nothing of `state.json` is printed as is.

Evidence: `Sources/KokoCore/ReadModel/ReadModel.swift:1-192`, `Sources/KokoCore/Workspace/WorkspaceState.swift:59-66`, `Sources/KokoCore/ReadModel/KokoCommand.swift:51-73`, `Sources/KokoPlatform/Apps/AppDisplayName.swift:4-20`, `ReadModelTests."two displays, a zoned and a free window, an empty and a hidden workspace encode to the exact JSON"`, `ReadModelTests."the state before the first launched event has no displays, encoded as an empty array"`, `KokoCommandTests."koko state prints the read model of the state file, decoded with the runtime state's codec"`

### It reads the state file and never writes

`core` · `tested`

The tool reads `state.json` in koko's Application Support folder (`~/Library/Application Support/dev.diegorv.koko-spaces/`, a fixed bundle id, since the tool runs outside the app bundle) and decodes it with the runtime state's own codec, migrations included. koko does not need to be running, no socket is involved, and the tool writes nothing. So the output can lag the live desk: koko writes a change of window titles alone 3 seconds late, and when koko is not running the output is the desk as koko last saw it. The help says both.

Evidence: `Sources/KokoCLI/KokoCLI.swift:5-29`, `Sources/KokoCore/ReadModel/KokoCommand.swift:3-29`, `:51-66`, `KokoCommandTests."koko state prints the read model of the state file, decoded with the runtime state's codec"`, `KokoCommandTests."help says the data can lag the live desk"`, `KokoCommandTests."help says that without koko running the data is the desk as koko last saw it"`

### Errors, help and the exit status

`corner case` · `tested`

The exit status is 0 when the JSON is printed. It is 1, with a message on standard error that names the file, when there is no state file ("koko: no runtime state at …; koko has not run yet"), when it cannot be read ("koko: cannot read …"), or when it does not decode ("koko: cannot decode …"). `koko --help`, `-h`, `help`, `koko state --help` and `koko state -h` print the help on standard output, exit 0 and do not read the file. `koko` with no arguments prints the help on standard error and exits 2; unknown arguments print "koko: unknown arguments: …" and the help on standard error and exit 2.

Evidence: `Sources/KokoCore/ReadModel/KokoCommand.swift:31-77`, `Sources/KokoCLI/KokoCLI.swift:18-28`, `KokoCommandTests."a missing state file exits non-zero with a message naming the path"`, `KokoCommandTests."an undecodable state file exits non-zero with a message naming the path"`, `KokoCommandTests."a state file that cannot be read exits non-zero with a message naming the path"`, `KokoCommandTests."help prints on standard output without reading the state file"`, `KokoCommandTests."a usage error exits 2 with the help on standard error"`

### Where the tool is installed

`core` · `untested`

The package has a `koko` executable product. `scripts/bundle.sh` builds it in release mode and puts it next to the app's executable, at `koko.spaces.app/Contents/MacOS/koko`. `scripts/install.sh` signs it before the app that contains it and links `~/.local/bin/koko` to the installed copy. If `~/.local/bin/koko` exists and is not a link, it is left alone and a warning says koko is not linked; if `~/.local/bin` is not on `PATH`, a warning says so. A plain `swift build` also builds it under `.build/`.

Evidence: `Package.swift:13-16`, `:36-40`, `scripts/bundle.sh:11`, `:19`, `:22`, `scripts/install.sh:3`, `:16-17`, `:35`, `:70-80`. The scripts have no test, and no run of the installed `koko state` is recorded in Issue 15's Comments.

## Not covered

- Changing anything from the command line: switching, sending, creating or deleting workspaces. There is only `koko state`. (Why: out of MVP 02 scope, "a CLI that changes anything", `docs/decisions/mvp-02-scope.md:52`.)
- Where each window is on screen, whether it is shown or parked, which window or display has focus, show all or build mode, the settings or the hotkeys. None of it is in the output. (Why: Issue 15 asks for workspaces, windows, zones and placements only; MVP 03 Issue 11 adds the displays and what each shows.)
- The live desk. The output is the last state koko wrote (see above), never asked of the running app. (Why: no socket, by design, Issue 15.)
- A notification when the output would change. The tool has none of its own; the bar bridge's `deskChanged` notification follows only the changes the bar snapshot holds (see [Bar bridge](bar-bridge.md)).
- The bundle id as the app name when the app cannot be found, as the bar snapshot does. `app` is `null` instead.

## Multiple displays

- `displays` lists every connected display with the workspace it shows, and each window and zone names its display. Windows on every display are tracked, so a window on another display appears in the workspace that display shows. A workspace's zones are its one layout, each naming the display that shows the workspace (`null` while it is hidden). Core-tested on two displays showing different workspaces, with a window and a zone on the second display and a hidden workspace with a zone (`ReadModelTests`). Not yet hand-checked: the owner runs `command koko state` with the MacBook and the AW2724HF in arrangement A after installing MVP 03 Issue 11. With the lid closed `displays` holds the AW2724HF alone, read from the code only.
- Each zone's `accordion` is the mark of the zone in the layout of the workspace, whichever display shows it (`ReadModelTests`, a vertical zone on the main fixture). Multiple displays: core-tested on fixture A (the AW2724HF and the MacBook both, a switch across, the AW2724HF unplugged) and Engine-tested on fixture A; to be hand-checked on arrangement A by the daily-workflow-gaps Issue 05 manual check, not recorded yet; arrangement B, the lid closed and three displays not checked by hand.
- Each zone's `apps` are the seats of the workspace's arrangement in use, whichever display shows it (`ReadModelTests`, on two displays). Not hand-checked: the daily-workflow-gaps Issue 04 manual check reads them on arrangement A.
- A window's `placement` and the `zones` are those of the current display configuration in the file; the arrangements koko keeps for other configurations are not printed. Not tested with more than one configuration.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| `5` | `schemaVersion` of the output | `Sources/KokoCore/ReadModel/ReadModel.swift` (`currentSchemaVersion`) |
| Pretty-printed, sorted keys | JSON formatting | `Sources/KokoCore/ReadModel/ReadModel.swift:179-184` |
| 0, 1, 2 | Exit status: printed; no file, unreadable or undecodable; usage | `Sources/KokoCore/ReadModel/KokoCommand.swift:27`, `:38-48`, `:75-77` |
| `dev.diegorv.koko-spaces` | Folder the tool reads `state.json` from | `Sources/KokoCLI/KokoCLI.swift:12` |
| `~/.local/bin/koko` | Where `scripts/install.sh` links the tool | `scripts/install.sh:16-17` |

## Divergences

- None found. Issue 15's projection, missing-file exit, help text and install wiring match the code.

## Open points

- No run of the installed tool, through the `~/.local/bin/koko` link, is recorded; the scripts are checked only by reading them.
- The tool decodes `state.json` while koko may be writing it. koko replaces the file atomically, so a read sees the old or the new file, never half of one; this is read from the code (`Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:28-31`), not tested from the tool's side.
