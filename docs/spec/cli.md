# koko CLI

The `koko` command asks the running app over a per-user socket and prints its reply, for scripts, Raycast and agents. It reads the desk (`koko ping`, `koko state`, which falls back to the runtime state file when koko is not running and whose JSON is described in [koko state](koko-state.md), `koko templates` and `koko rules`) and changes it (`switch`, `move-workspace`, `swap`, `send`, `zone`, `rename`, `renumber`, `delete`, `show-all`, `new`, `template`, `variant` and `save`), brings a window forward (`focus`) or moves the keyboard to a display (`focus-display`), and changes the app rules and preferred displays of the settings (`rule-set`, `rule-remove` and `prefer`; `arrangement save` also updates the app rules of the apps on the desk). `koko switch` set the contract every later command reuses: selectors, reply, error and exit codes, `--json`, `--dry-run`, `--if-rev` and busy states. A Claude Code skill, shipped in the bundle, teaches agents to drive it. The decision behind the socket is [ADR-0013](../adr/0013-cli-over-a-per-user-socket.md), and the plan for the rest of the commands is `.scratch/cli-evolution/spec.md`.

## Command index

Every command that changes the desk takes `--dry-run`, `--if-rev <revision>` and `--json`, and can also answer `not_trusted`, `not_ready`, `revision_conflict` (with `--if-rev`) and `shutting_down`. Every command can end in `usage` (exit 2) and in the exit-69 cases. The table lists the other codes; the Issue is the `.scratch/cli-evolution/` Issue that built the command, or the feature and Issue named.

| Command | What it does | Event | Other error codes | Issue |
| --- | --- | --- | --- | --- |
| [`koko ping`](#koko-ping) | The app's version, pid, readiness, trust and revision | none, a read | `shutting_down` | 01 |
| [`koko state [--offline]`](#koko-state) | The read model, live, or from `state.json` when koko is not running | none, a read | `shutting_down`; exit 1 when the file fallback cannot read the file | 03 |
| [`koko log [--last <n>] [--category events\|socket] [--json]`](#koko-log) | The last lines of koko's own event log, its day files, read with koko running or not | none, a read of the file | exit 1 when the file is missing or unreadable | cli-agent-session-gaps 04 |
| [`koko templates`](#koko-templates) | Every template with its zones | none, a read | `shutting_down` | 08 |
| [`koko switch <workspace> --display <display>`](#koko-switch) | Shows a workspace on a display; refuses one another display shows | `switchToNumber(n, display:)`, or `switchTo(id, display:)` for an unnumbered workspace | `no_such_display`, `no_such_workspace`, `ambiguous`, `refused` | 04, explicit-cli 03 |
| [`koko move-workspace <workspace> --display <display>`](#koko-move-workspace) | Puts a workspace on a display and hides the one it showed: moves it from the display that shows it, or switches the display to it when it is hidden | `moveWorkspaceToDisplay(from:to:)`, `switchTo(id, display:)`, or none when the display already shows it | `no_such_workspace`, `ambiguous`, `no_such_display`, `refused` | 15, workspace-move-swap 01 |
| [`koko swap <workspace> --display <display>`](#koko-swap) | Swaps the workspace another display shows with the named display's | `swapShownWorkspaces(from:to:)`, or none when the display already shows it | `no_such_workspace`, `ambiguous`, `no_such_display`, `refused` | workspace-move-swap 01 |
| [`koko send <workspace> --window front`](#koko-send) | Sends the focused display's front window to a numbered workspace | `sendFrontWindow(toNumber:)` | `no_such_workspace`, `ambiguous`, `refused` | 05 |
| [`koko send <workspace> --window <key>`](#send-and-zone-by-window-key) | Sends a window, by its key, to any workspace, with no focus change | `sendWindow(key, to:)` | `no_such_window`, `refused`, `no_such_workspace`, `ambiguous` | 09 |
| [`koko zone <n> --window front [--seat]`](#koko-zone) | Puts the focused display's front window in zone n; `--seat` also seats its app there | `putFrontWindowInZone(n)` | `refused`, `no_such_zone` | 05 |
| [`koko zone <n> --window <key> [--seat]`](#send-and-zone-by-window-key) | Puts a window, by its key, in zone n of its shown workspace, with no focus change; `--seat` also seats its app there | `putWindowInZone(key, zone:)` | `no_such_window`, `refused`, `no_such_zone` | 09 |
| [`koko focus <window-key>`](#koko-focus) | Raises a window and gives it the keyboard | `focusWindow(key)` | `no_such_window`, `refused` | 14 |
| [`koko focus-display <display>`](#koko-focus-display) | Gives the keyboard to a display's front window; no window moves | `focusDisplay(display)` | `no_such_display` | explicit-cli 03 |
| [`koko rename <workspace> <name>`](#koko-rename) | Renames a workspace | `rename(id, to:)` | `no_such_workspace`, `ambiguous`, `refused` | 06 |
| [`koko renumber <workspace> <n>`](#koko-renumber) | Gives a workspace number n; the workspace that held it takes the old one | `renumberWorkspace(id, to:)`, or none when it has n already | `no_such_workspace`, `ambiguous`, `refused` | workspace-move-swap 04 |
| [`koko delete <workspace> --yes --display <display> --into <workspace>`](#koko-delete) | Deletes a workspace; its windows join the workspace `--into` names | `delete(id, display:, into:)` | `no_such_display`, `no_such_workspace`, `ambiguous`, `refused` | 06 |
| [`koko show-all [--off]`](#koko-show-all) | Brings every window on screen; `--off` ends show all | `showAll`, which toggles, or none when the view would not change | `refused` | 06, modes-and-show-all 01, 02 |
| [`koko new [--name <name>] --display <display>`](#koko-new) | Creates a workspace and shows it, with no name prompt | `createWorkspace(name:display:)` | `no_such_display`, `refused` | 07 |
| [`koko template <name> --workspace <workspace>`](#koko-template-and-koko-variant) | Applies a template to a workspace, shown or hidden | `applyTemplate(_:to:)` | `no_such_workspace`, `ambiguous`, `refused`, `no_such_template` | 08, explicit-cli 07 |
| [`koko variant <name\|n> [--gather] --workspace <workspace>`](#koko-template-and-koko-variant) | Makes a variant of a workspace, shown or hidden, the active one, and with `--gather` gathers seated apps' windows into a shown one | `applyVariant(_:to:)`, `gather(on:)` | `no_such_workspace`, `ambiguous`, `refused`, `no_such_variant` | 08, explicit-cli 07 |
| [`koko save <name> [--overwrite] --workspace <workspace>`](#koko-save) | Saves a workspace's zones as a template of the owner's | none, a settings write (`UserSettings.saveTemplate`, `overwriteTemplate`) | `no_such_workspace`, `ambiguous`, `refused` | 08, explicit-cli 07 |
| [`koko variant-add <name> --workspace <workspace>`](#koko-variant-add-koko-variant-rename-and-koko-variant-delete) | Adds a copy of the active variant of a workspace and makes it active | `createVariant(named:in:)` | `no_such_workspace`, `ambiguous`, `refused` | 12, explicit-cli 07 |
| [`koko variant-rename <name\|n> <new-name> --workspace <workspace>`](#koko-variant-add-koko-variant-rename-and-koko-variant-delete) | Renames a variant of a workspace | `nameVariant(_:to:in:)` | `no_such_workspace`, `ambiguous`, `refused`, `no_such_variant` | 12, explicit-cli 07 |
| [`koko variant-delete <name\|n> --yes --workspace <workspace>`](#koko-variant-add-koko-variant-rename-and-koko-variant-delete) | Deletes a variant of a workspace | `removeVariant(_:in:)` | `no_such_workspace`, `ambiguous`, `refused`, `no_such_variant` | 12, explicit-cli 07 |
| [`koko seat <bundle-id> <n> [--variant <name\|n>] --workspace <workspace>`](#seat-and-unseat) | Seats an app in zone n of a variant of a workspace, with no window | `seatApp(_:zone:variant:in:)` | `no_such_workspace`, `ambiguous`, `refused`, `no_such_variant`, `no_such_zone` | 13, explicit-cli 07 |
| [`koko unseat <bundle-id> [--variant <name\|n>] --workspace <workspace>`](#seat-and-unseat) | Removes an app's seat in a variant of a workspace | `unseatApp(_:variant:in:)` | `no_such_workspace`, `ambiguous`, `refused`, `no_such_variant` | 13, explicit-cli 07 |
| [`koko rules`](#koko-rules) | The app rules of the settings, the active profile's preferred displays, and each connected display's slot | none, a read | `shutting_down` | 11, display-profiles 01, 04 |
| [`koko rule-set <bundle-id> <workspace> [--switch]`](#koko-rule-set-koko-rule-remove-and-koko-prefer) | A new window of the app joins the numbered workspace, without switching unless `--switch` | `appRulesChanged(rules:)`, and a settings write | `no_such_workspace`, `ambiguous`, `refused` | 11 |
| [`koko rule-remove <bundle-id>`](#koko-rule-set-koko-rule-remove-and-koko-prefer) | Removes the app's rule | `appRulesChanged(rules:)`, and a settings write | none | 11 |
| [`koko prefer <workspace> <slot>\|--clear`](#koko-rule-set-koko-rule-remove-and-koko-prefer) | Sets or clears the slot a numbered workspace prefers in the active profile | `displayProfilesChanged(profiles:active:)`, and a settings write | `no_such_workspace`, `ambiguous`, `refused`, `usage` | 11, display-profiles 04 |
| [`koko profile list`](#koko-profile-and-koko-display-rule) | The display profiles and the active one | none, a read | `shutting_down` | display-profiles 01 |
| [`koko profile add\|remove\|use <name>`](#koko-profile-and-koko-display-rule) | Adds a profile with no rules, removes one, or makes one active | `displayProfilesChanged(profiles:active:)`, and a settings write | `usage` (remove, use), `refused` (add) | display-profiles 01 |
| [`koko display-rule list <profile>`](#koko-profile-and-koko-display-rule) | A profile's slot rules | none, a read | `usage`, `shutting_down` | display-profiles 01 |
| [`koko display-rule add <profile> <slot> --name <text>\|--uuid <uuid>`, `remove <profile> <slot>`, `add-uuid <profile> <slot> <uuid>`](#koko-profile-and-koko-display-rule) | Adds, removes or extends a slot rule of a profile | `displayProfilesChanged(profiles:active:)`, and a settings write | `usage`, `refused` (add, add-uuid) | display-profiles 01 |
| [`koko arrangement list`](#koko-arrangement) | The saved arrangements of every profile, with their save times, the active profile and the connected combination | none, a read | `shutting_down` | display-profiles 03, arrangement-details-ui 02 |
| [`koko arrangement show [<combination>]`](#koko-arrangement) | One saved arrangement of the active profile in full: each slot's workspace, each saved workspace's zones and placements | none, a read | `usage`, `refused`, `shutting_down` | arrangement-details-ui 02 |
| [`koko arrangement save\|apply [<combination>]\|remove [<combination>]`](#koko-arrangement) | Saves the desk for the active profile and the connected combination, applies it, or forgets one; a save also updates the app rules of the apps on the desk | `saveArrangement(at:)`, `applyArrangement`, `removeArrangement(combination:)`; for `save` also `appRulesChanged(rules:)` and a settings write | `usage`, `refused` | display-profiles 03 |
| [`koko --version`, `koko --help`](#help-and---version-never-connect) | The client's build, and the usage of every command, with koko closed | none | none | 01 |

## Behaviors

### koko ping

`core` · `tested`

`koko ping` sends `{"command":"ping","protocol":1}` and prints the reply on standard output as one line of JSON with sorted keys and a trailing newline, then exits 0:

```json
{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}
```

`app` is the app's version and build, as "<short version> (<build>)", `pid` the app's process id, `ready` whether koko has had its first launch (`state.isLaunched`), `revision` the Engine's revision token, `"<pid>:<n>"`, which agents pass back exactly as they got it, and `trust` one of `"trusted"`, `"untrusted"` and `"revoked"`. The app answers while untrusted and before its first launch. It reads readiness, trust and the revision in one read between two steps of its Engine's loop, so the three always match. Once koko is quitting, the reply is the error `shutting_down` (exit 4). `ping` always prints JSON and takes no flag: `koko ping --json` and `koko ping extra` are usage errors (exit 2).

When the reply's `app` differs from the client's own build, the client writes "koko: warning: koko <app> is running, and this is koko <own>" on standard error; the output and the exit status do not change. A client with no version of its own (a `swift run` build) prints no warning.

Evidence: `Sources/KokoCore/Command/CommandRequest.swift`, `Sources/KokoCore/Command/CommandReply.swift`, `Sources/KokoCore/ReadModel/KokoCommand.swift`, `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`reply(to:app:)`), `Sources/KokoSpaces/KokoSpacesApp.swift`, `KokoCommandTests."ping prints koko's reply and exits 0"`, `EngineRequestTests."ping reads readiness, trust and the revision between two loop steps"`, `EngineRequestTests."a state read after finish gives nil and the socket answers shutting_down"`, `KokoCommandTests."a reply from another build prints a warning on stderr"`, `CommandReplyTests."a ping reply encodes as one sorted line"`, `CommandReplyTests."each trust reading has its own text"`, `CommandRequestTests."ping encodes as one sorted line with the protocol"`

### koko state

`core` · `tested`

`koko state` sends `{"command":"state","protocol":1}`. The app answers between two steps of its Engine's loop with the read model's text (`{"app":…,"ok":true,"protocol":1,"state":"…"}`), and the client prints that text as it is plus a newline, so the output is byte for byte what the file path prints, with `source: "live"`, the `revision`, `pid`, `trust` and `focusedDisplay`. When koko is not running (no socket file, or a refused connection) the client reads `state.json` instead and writes one line on standard error saying so; `koko state --offline` reads the file and never asks. When koko accepts the connection but does not reply within 5 s, or replies `protocol_mismatch`, the client exits 69 and reads no file. The keys, the fallback and its messages are in [koko state](koko-state.md).

Evidence: `Sources/KokoCore/ReadModel/KokoCommand.swift` (`liveState`), `Sources/KokoCore/Command/CommandParser.swift`, `Sources/KokoPlatform/Engine/Engine+ReadModel.swift`, `CommandRequestTests."state encodes as one sorted line with the protocol"`, `CommandReplyTests."a state reply carries the read model's text as it is"`, `KokoCommandTests."state prints the live read model when koko answers"`, `KokoCommandTests."state falls back to state.json with source file and a line on stderr when koko is not running"`, `KokoCommandTests."state --offline never asks koko"`, `KokoCommandTests."state with koko not responding exits 69 and reads no file"`, `LiveCommandSocketTests."state over the socket returns the engine's read model"`

### koko log

`core` · `tested`

`koko log` reads koko's own event log, the day files `~/Library/Application Support/dev.diegorv.koko-spaces/events-AAAA-MM-DD.jsonl` (one per UTC day, oldest first), and never asks the running app, so it works with no `sudo`, no predicate and while koko is not running. It prints one line per record, oldest first: `<time> <category> <level> <text>`, the time in UTC ISO 8601 to the second, as `2026-11-27T10:15:33Z events notice announce on AW2724HF`. `--last <n>` (1 or more) prints the last n records, counted after `--category events` or `--category socket` keeps one category; with neither flag it prints every record. `--json` prints each record as its own line of JSON with sorted keys, `{"category","level","text","time"}`. It prints and exits; it does not follow. A line that does not decode, such as one torn by a crash, is skipped. With no day file it exits 1 with `koko: no event log at <folder>; koko has not written one yet`, and with a day file it cannot read, exit 1 naming the file; with `--json` either prints the client-decided error object on standard output too, code `no_event_log` or `cannot_read_event_log`. What the file holds is in [Event log](persistence-and-recovery.md#event-log).

Evidence: `Sources/KokoCore/ReadModel/KokoCommand.swift` (`log`), `Sources/KokoCore/Command/CommandParser.swift` (`parseLog`), `Sources/KokoCore/EventLog/EventLogRecord.swift`, `Sources/KokoPlatform/EventLogFile/EventLogFile.swift` (`read(at:)`), `Sources/KokoCLI/KokoCLI.swift`, `KokoCommandTests."log --last 3 prints the last three records, oldest first, without asking koko"`, `KokoCommandTests."log --category keeps one category, and --last counts within it"`, `KokoCommandTests."log --json prints each record as one line of JSON"`, `KokoCommandTests."log with no file names it and exits 1"`, `KokoCommandTests."log --json with no file prints the client error object and exits 1"`, `CommandParserTests."log with a bad flag, value or operand is a usage error"`, `EventLogFileTests."reading gives the rotated file, then the current one, and nil when neither exists"`

### koko switch

`core` · `tested` · `multi-display`

```
koko switch <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]
```

A switch does exactly what ⌃⌥⌘ and a digit does, on the display it names (see [Which display a switch acts on](switching-and-show-all.md#which-display-a-switch-acts-on)). The flags come in any order after `switch`. The client sends `{"command":"switch","display":…,"dryRun":…,"ifRevision":…,"protocol":1,"workspace":…}`, with `ifRevision` left out when not given; the selectors travel as typed and are resolved in the app, inside the Engine's loop, against the desk at that moment, because only the loop knows the current desk.

The app resolves the display first, then the workspace (`CommandResolver`). A numbered workspace becomes the hotkey's `switchToNumber(n, display:)`, any other `switchTo(id, display:)`, both on the resolved display, and the Engine handles that event as it handles the hotkey's. A switch to the workspace the display already shows re-asserts the desk and replies `ok: true, changed: false`, unless it ends build mode there: a switch on the build display replies `changed: true` with `ended` naming build mode and the prompts it closed (see [The reply of a command that changes the desk](#the-reply-of-a-command-that-changes-the-desk)). The reply's `acted` is `{"workspace":{…}}`, the workspace named.

During show all a switch is `refused` before anything else (see [Show all refuses the commands that would move windows](#show-all-refuses-the-commands-that-would-move-windows)). A workspace another display already shows is `refused` (exit 4), with and without `--dry-run`, and no event is sent, so build mode and the name prompt stay as they are: "<workspace name> is shown on <that display's name>; use koko move-workspace or koko swap to bring it to <the named display's name>, or koko focus-display '<that display's key>' to go there". A display's name is the one macOS gives it, or its key when koko has none, as in a move's message. The hotkey's focus-only move is a different operation from the one the command names, so the CLI names the commands that do each: [`move-workspace`](#koko-move-workspace) or [`swap`](#koko-swap) bring the workspace to the display named, and [`focus-display`](#koko-focus-display) moves the keyboard to the display that shows it (explicit-cli Issue 03, which replaces cli-evolution's `focusOnly: true` reply). ⌃⌥⌘ and a digit, ⌃⌥⌘B, the menu and `koko://switch` keep the focus-only move: a hotkey has no display argument (see [Switching to the workspace another display shows](switching-and-show-all.md#switching-to-the-workspace-another-display-shows)).

`--display` is required, with `--dry-run` too, as on `move-workspace`, and on every display-scoped command (`switch`, `new`, `delete`): without it the command is a usage error (exit 2), "koko: switch needs --display" (or "<command> needs --display"), decided before any connection; `--help` needs none. `--display focused` is the explicit way to ask for the focused display, the display a hotkey acts on. The focused display is inferred (the last activated window, click or switch, or opening the status menu) and `--if-rev` does not guard it, so the CLI never picks it silently (explicit-cli Issue 01, which replaces cli-evolution's "no `--display` means the focused display"). Hotkeys, the menu and `koko://` URLs still act on the focused display.

Raycast: a script command calls the binary by its full path, since Raycast's `PATH` may not hold `~/.local/bin`:

```sh
#!/bin/sh
# @raycast.schemaVersion 1
# @raycast.title Workspace 2 on the main display
# @raycast.mode silent
~/.local/bin/koko switch 2 --display main
```

Success prints nothing, so Raycast shows nothing; `koko switch 9 --display main` with no workspace 9 exits 3 with "koko: No workspace 9" on standard error.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseSwitch`), `Sources/KokoCore/Command/CommandResolver.swift`, `Sources/KokoPlatform/Engine/Engine+Command.swift`, `CommandParserTests."switch takes a workspace, a display and the mutation flags"`, `CommandParserTests."switch without a workspace, with an unknown flag or with --if-rev and no value is a usage error"`, `CommandParserTests."a display-scoped command without --display is a usage error, also with --dry-run"`, `CommandParserTests."a display-scoped command's --help needs no --display"`, `CommandParserTests."switch takes each kind of display selector"`, `KokoCommandHelpTests`, `CommandRequestTests."switch encodes its selectors and flags as one sorted line"`, `CommandResolverTests."switch 2 resolves to switchToNumber on the focused display"`, `CommandResolverTests."an unnumbered workspace resolves to switchTo with its id and display"`, `CommandResolverTests."a workspace the other display shows is refused, naming move-workspace, swap and focus-display"`, `EngineRequestTests."a switch is answered after state.json is written, with the new revision and the display used"`, `EngineRequestTests."a switch to a workspace the other display shows is refused and handles nothing"`, `EngineRequestTests."a refused switch to a workspace the other display shows leaves show all on"`, `KokoCommandHelpTests`, `LiveCommandSocketTests."koko switch over the socket switches the desk and the windows get their restores"`

### koko move-workspace

`core` · `tested` · `multi-display`

```
koko move-workspace <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]
```

It puts a workspace on a display. `koko switch` cannot: it refuses a workspace another display shows. The workspace is a [selector](#workspace-and-display-selectors) as for `switch`, and so is the display: `focused`, `main`, a reading-order ordinal or a key. Quote a key, `--display '37D8832A-2D66-02CA-B9F7-8F30A301B230#0'`: a `#` at the start of a shell word starts a comment in zsh. The client sends `{"command":"move-workspace","display":…,"dryRun":…,"ifRevision":…,"protocol":1,"workspace":…}`, with the key names of `switch`.

`--display` is required, with `--dry-run` too: the display is part of what the command means, not a confirmation. Without it the command is a usage error (exit 2), "koko: move-workspace needs --display", decided before any connection. A missing workspace ("move-workspace needs a workspace"), a second one ("move-workspace takes one workspace: 2 3"), `--display` or `--if-rev` with no value, and any other flag (`--yes`, `--window`, `--name`, `--overwrite`, each "unknown option for move-workspace: <flag>") are usage errors too. `--display focused` is accepted: the caller typed it, so it is an explicit summon. It names the focused display when the request runs, and is `no_such_display` when there is none.

The app resolves the display first, then the workspace (`CommandResolver.resolveMoveWorkspace`), with the codes and choices of `switch`, and then picks one of three outcomes by where the workspace is shown:

1. **The display already shows it.** No events: build mode and the name prompt stay as they are, no focus moves, and the reply says `changed: false`.
2. **No display shows it.** The app sends `switchTo(id, display:)`, a numbered workspace too, and the result is what `koko switch` does to a hidden workspace: the display shows it, the workspace it showed becomes its `previous`, build mode and the name prompt end when it is the build display, the display becomes the focused display and the workspace's front member is focused.
3. **Another display shows it.** The app sends `moveWorkspaceToDisplay(from:to:)`, from the display that shows it to the display named, as ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← do (see [Moving the shown workspace to the next display](displays.md#moving-the-shown-workspace-to-the-next-display), ADR-0014). The workspace goes to the display named, and the workspace that display showed is hidden and becomes its `previous`, so ⌃⌥⌘B there brings it back. The display the workspace left shows, never the workspace just hidden, the lowest-numbered hidden workspace whose preferred display (`koko prefer`) is that display; else the lowest-numbered hidden empty workspace that prefers no other connected display; else a new workspace, minted as ⌃⌥⌘N mints it, with no name prompt and no build mode. Its `previous` and every `returning` entry are left alone. The move ends show all, and build mode and the name prompt when the build display is one of the two (a new workspace keeps its default name), makes the named display the focused display and focuses the moved workspace's front member there, or activates koko when it has no shown member. With three displays, only those two change. A move is never a swap: to exchange two displays' workspaces, use [`koko swap`](#koko-swap).

With one display connected, a workspace is shown there or hidden, so the first two outcomes cover it; the hotkey's "No other display" never comes from the CLI. The reply of a move of workspace 2 from the AW2724HF to the MacBook, with no empty hidden workspace:

```json
{"acted":{"workspace":{"id":2,"name":"Workspace 2","number":2}},"app":"0.4.0 (57)","changed":true,"display":"6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0","dryRun":false,"ended":[],"focusOnly":false,"messages":["AW2724HF now shows Workspace 3 (new)"],"ok":true,"protocol":1,"revision":"68444:14","workspace":{"id":3,"name":"Workspace 3","number":3}}
```

- `display` is the key of the display named by `--display`, in all three outcomes, also when nothing changed.
- `focusOnly` is false.
- `messages` holds, for a move from another display, "<display name> now shows <workspace name>", the name macOS gives the display the workspace left (its key when koko has no name for it) and the workspace it now shows, with " (new)" when the move created it; it is the line the hotkey's HUD shows. It is empty for the other two outcomes.
- `acted` names the workspace given, as the desk was before the move.
- `workspace` is the workspace the move created, as `koko new` replies it, and null when none was created.
- `changed` comes from the revision: true for a move or a switch, which change `displays[].activeWorkspace`, and false when the display already shows the workspace. A `--dry-run` move or switch answers `changed: true`, with the same `messages` and `workspace`, and moves nothing.
- `--dry-run` and `--if-rev` work as for `switch`. No busy state refuses the command: its event goes to the reducer as ⌃⌥⌘⇧→'s does. `--if-rev` guards the preferred displays too: each workspace's `preferredDisplay` is in `koko state` and in the revision, so a `prefer` since the agent's read refuses the move with `revision_conflict`. The message says what the display left now shows.

The keyboard goes to the named display, as after the hotkey: an agent that moves a workspace onto its own terminal's display loses the keyboard to that workspace's front window.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseMoveWorkspace`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveMoveWorkspace`), `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift` (`moveWorkspaceToDisplay`), `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`display(otherThan:showing:)`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`reply(to:app:)`), `MoveWorkspaceTests."moving 3 to the AW hides 1 there, gives the MacBook the empty hidden 5, focuses 3's front window on the AW and announces what the MacBook shows"`, `MoveWorkspaceTests."a hidden workspace that prefers the MacBook fills it, the lowest-numbered first"`, `MoveWorkspaceTests."a move there and back is no undo, the AW gets a new workspace 6 and ⌃⌥⌘B on the AW brings the first move's hidden 1 back"`, `MoveWorkspaceTests."moving to the same display, or from or to one that is not connected, changes nothing"`, `CommandParserTests."move-workspace takes a workspace, a required display and the mutation flags"`, `CommandParserTests."move-workspace without --display, without a workspace or with a flag it does not take is a usage error"`, `CommandParserTests."move-workspace --help prints the help with its line and the required display, and never asks the app"`, `CommandRequestTests."move-workspace encodes its selectors and flags as one sorted line with the switch keys"`, `CommandResolverTests."move-workspace moves, switches or does nothing by where the workspace is shown"`, `CommandResolverTests."with one display, move-workspace switches a hidden workspace there or does nothing"`, `CommandResolverTests."move-workspace and swap refuse an unknown workspace or display with Issue 04's codes and choices"`, `EngineRequestTests."koko move-workspace of a workspace the AW shows puts it on the MacBook, hides the MacBook's, mints one for the AW and says so after the write"`, `EngineRequestTests."a dry-run move-workspace replies as the move would, with its message and new workspace, and moves nothing"`, `EngineRequestTests."prefer moves the revision; a move with the if-revision from before the prefer is refused"`, `RandomSequenceTests` (`displayMoves`), `EngineRandomSequenceTests` (`koko move-workspace`). Multiple displays: core-tested on fixture A (both directions, from a display that is not focused, show all, the name prompt, preferred displays), on fixture B through the hotkey, with three displays (the third untouched, a workspace preferring the third display not picked) and with one display (`lidClosed`: the resolver, and the move guard); Engine-tested on fixture A; to be hand-checked on arrangement A (workspace-move-swap Issue 01's hand check). The lid closed during a move and identical monitors are not tested.

### koko swap

`core` · `tested` · `multi-display`

```
koko swap <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]
```

It swaps two displays' workspaces: the workspace, which another display shows, goes to the display named, and the workspace that display showed goes to the display the first one left (ADR-0014). Both are named because there may be more than two displays. The selectors, `--display` (required, with `--dry-run` too: "koko: swap needs --display"), the usage errors ("swap needs a workspace", "swap takes one workspace: 2 3", "unknown option for swap: <flag>") and the request's keys are those of `move-workspace`, with `"command":"swap"`. It has no hotkey.

The app resolves the display, then the workspace (`CommandResolver.resolveSwap`), with the codes and choices of `move-workspace`, then:

1. **The display already shows it.** No events, and the reply says `changed: false`.
2. **Another display shows it.** The app sends `swapShownWorkspaces(from:to:)`, from that display to the display named. The swap ends build mode and the name prompt when the build display is one of the two (a new workspace keeps its default name), leaves `previous` and `returning` alone, makes the named display the focused display and focuses the moved workspace's front member there, or activates koko when it has no shown member. Each free frame is mapped onto the other display, so a swap there and back puts every window back at its frame. With three displays, only those two change.
3. **No display shows it.** Refused (exit 4), with or without `--dry-run`: `{"app":"0.4.0 (57)","error":{"choices":[],"code":"refused","message":"workspace Mail is not shown on any display; use koko move-workspace"},"ok":false,"protocol":1,"revision":"68444:13"}`.

The reply's `display` is the display named, `focusOnly` is false, `messages` is `[]`, `workspace` is null and `acted` names the workspace given; `changed`, `--dry-run` and `--if-rev` work as for `move-workspace`. No busy state refuses it.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseSwap`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveSwap`), `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift` (`swapShownWorkspaces`), `MoveWorkspaceTests."swapping the MacBook with the AW maps each free frame onto the other display and focuses the moved window there"`, `MoveWorkspaceTests."swapping a display with itself or with one that is not connected changes nothing"`, `CommandParserTests."swap takes a workspace, a required display and the mutation flags"`, `CommandParserTests."swap without --display, without a workspace or with a flag it does not take is a usage error"`, `CommandRequestTests."swap encodes its selectors and flags as one sorted line with the switch keys"`, `CommandResolverTests."swap exchanges a workspace another display shows with the named display's, and does nothing when that display shows it"`, `CommandResolverTests."swap refuses a workspace no display shows and names move-workspace"`, `EngineRequestTests."koko swap swaps the two displays' workspaces after the write and replies with the destination"`, `EngineRequestTests."a dry-run swap replies changed true and moves nothing"`, `EngineRequestTests."koko swap of a hidden workspace is refused and names move-workspace"`, `RandomSequenceTests` (`displaySwaps`), `EngineRandomSequenceTests` (`koko swap`). Multiple displays: core-tested on fixture A, fixture B and with three displays through `swapShownWorkspaces`; Engine-tested on fixture A; to be hand-checked on arrangement A (workspace-move-swap Issue 01's hand check).

### koko send

`core` · `tested` · `multi-display`

```
koko send <workspace> --window <key|front> [--dry-run] [--if-rev <revision>] [--json]
```

`--window` is required (see [What both share](#what-both-share)). With `--window front`, a send does exactly what ⌃⌥⌘⇧ and a digit does (see [Sending the front window](send-and-hotkeys.md#sending-the-front-window)): the front window of the focused display leaves its workspace and joins the one named. The client sends `{"command":"send","dryRun":…,"ifRevision":…,"protocol":1,"workspace":…}`. The workspace is a [selector](#workspace-and-display-selectors), resolved in the app (`CommandResolver.resolveSend`), which checks in this order:

1. The workspace: an unknown one is `no_such_workspace`, with the selectors that exist as choices, and a shared name is `ambiguous`. This comes before the front window, so the CLI names a typo even where the hotkey stays silent.
2. Its number: a workspace with none (past nine) is `refused`, "send needs a numbered workspace". To reach one by `id:`, name the window with [`--window`](#send-and-zone-by-window-key).
3. The front window: with none, or one that is left alone or not on screen, it is `refused`, "no front window".
4. A send to the workspace the front window is already in sends no event and replies `ok: true, changed: false`.

Otherwise the app sends the hotkey's own event, `sendFrontWindow(toNumber:)`, so the focus moves as after the hotkey: to the next most recently focused window of the source workspace, or to koko when none is left. The send records no seat: the window takes the target workspace's seat for its app, if there is one. During show all it is refused (see [Show all refuses the commands that would move windows](#show-all-refuses-the-commands-that-would-move-windows)); the hotkey's send goes through. A send to the workspace another display shows restores the window there. The reply's `display` is the focused display's key, also when the window lands on another display; `messages` then holds the HUD's "<bundle id> moved to <display name>" (the display's name, or its key when koko has none) once, also for a dry run, and on a real run the HUD shows it as it does after the hotkey (see [Sending to the workspace another display shows](send-and-hotkeys.md#sending-to-the-workspace-another-display-shows)). When the target seats the window's app, `messages` also holds the HUD's "<bundle id> went to zone <n> (seat) of <workspace name>" once, after the moved line when there is one, real run and dry run alike, whether a display shows the target or not (see [Sending the front window](send-and-hotkeys.md#sending-the-front-window)). Otherwise it is empty: the "No workspace n" text never comes up, since the resolver refuses that case first. `acted` names the target workspace and the window, `{"window":{"app","key"},"workspace":{…}}`, so the reply says which window `--window front` was.

Evidence for the moved and seat lines: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` (`move`), `SendTests."a send that lands the window on another display announces it there, by hotkey and by key, and one that does not stays silent"`, `EngineRequestTests."koko send to a workspace another display shows says the window moved there, dry run too"`, `SeatsTests."a send to a hidden workspace that seats the app gives the zone, parks the window, and the next switch restores it to the zone"`, `SeatsTests."on fixture A a send to the workspace the AW2724HF shows that seats the app restores it into that zone on the AW"`, `SendTests."sendWindow between hidden workspaces keeps the window parked"`, `EngineRequestTests."koko send into a seat on another display says where it moved and that the seat placed it, dry run too"`.

### koko zone

`core` · `tested` · `multi-display`

```
koko zone <n> --window <key|front> [--seat] [--dry-run] [--if-rev <revision>] [--json]
```

`--window` is required (see [What both share](#what-both-share)). `koko zone n --window front` does exactly what ⌃⌥⌘ and F-n does (see [Putting the front window in a zone](send-and-hotkeys.md#putting-the-front-window-in-a-zone)): the front window of the focused display goes in zone n of its workspace's layout, the `zones[].number` of `koko state`. The client sends `{"command":"zone","dryRun":…,"ifRevision":…,"protocol":1,"zone":n}`. `n` is a whole number of 1 or more in plain digits; anything else (`0`, `x`, `01`, `+1`) is a usage error. There is no upper cap in the client: only the app knows the layout. The app (`CommandResolver.resolveZone`) checks in the order the hotkey's rule does, so both refuse the same case first:

1. Show all: `refused`, "show all is on; run koko show-all --off first", as for `send` (see [Show all refuses the commands that would move windows](#show-all-refuses-the-commands-that-would-move-windows)).
2. The zone: a layout with fewer than n zones is `no_such_zone`, "No zone n", with the zone numbers `"1"`...`"k"` as choices, empty with no layout. This comes before the front window, as on the hotkey.
3. The front window: with none, or one that is left alone or not on screen, `refused`, "no front window".

Otherwise the app sends `putFrontWindowInZone(n)`: the window is snapped to the zone, joins any windows stacked there, and is focused, as after the hotkey. Outside build mode no seat changes; in build mode the snap seats the app when the zone is on the build display, as the hotkey's does. The reply's `display` is the focused display's key, `messages` is empty and says nothing about seats, and `acted` names the window and its workspace, plus `acted.variant`, the active variant, when the snap seats the app in build mode.

`--seat` (explicit-seats Issue 01) places and seats in one command, in or out of build mode: the client adds `"seat":true` to the request line (only when given, so a line without it is unchanged), the app sends `putFrontWindowInZone(n, seats: true)` (or `putWindowInZone(key, zone: n, seats: true)` with a key), and the snap also seats the window's app in that zone of the active variant, for the current display configuration, last in the zone's list and out of any other zone, as `koko seat` does. The checks above come first, unchanged. The reply's `acted.variant` names the variant seated (the active one); `messages` stay empty. `--seat` is a usage error on any other command ("unknown option for send: --seat").

### What both share

`core` · `tested`

Both commands require `--window`: a window key (see [send and zone by window key](#send-and-zone-by-window-key)) or `front`, the front window of the focused display that their hotkeys act on. There is no implicit window: without `--window`, also with `--dry-run`, the command is a usage error (exit 2) decided before any connection, "koko: send needs --window <key> or --window front" (or "zone …"). `front` is matched exactly, lowercase, and leaves the `window` key out of the request line, so the app resolves the front window as described above. Neither command takes `--display`: with `--window front` they act on the focused display, as their hotkeys do. A `--display` anywhere is a usage error (exit 2) decided before any connection: "koko: send acts on the focused display; it takes no --display" (or "zone …"). A missing argument or a second one is a usage error too. `--dry-run`, `--if-rev` and `--json` work as for `switch`, and during a drag, an open prompt or a pending desk re-assert each command does what its hotkey does. That last part is inferred, not tested for send and zone: both go through the same `commandReply` path and reducer as `switch`, whose `EngineRequestTests."a switch while the name prompt is open closes it, as the hotkey does"` covers the open prompt.

"Front window" is koko's own focus tracking (see [Which window counts as the front window](send-and-hotkeys.md#which-window-counts-as-the-front-window)), not whatever macOS has in front. koko does not track Raycast's panel, so from a Raycast script command the front window is the window you were using before Raycast opened. From a terminal, it is the terminal's own window if koko tracks it, so `koko send 3 --window front` typed in a tracked terminal sends the terminal itself. Agents name the window with [`--window <key>`](#send-and-zone-by-window-key).

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseSend`, `parseZone`, `helpOrDisplay`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveSend`, `resolveZone`), `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` (`frontWindow(on:)`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`reply(to:app:)`), `CommandParserTests."send takes a workspace and zone a zone number, and --window front is the front-window request"`, `CommandParserTests."send and zone without --window are a usage error, also with --dry-run"`, `CommandParserTests."send and zone refuse --display"`, `CommandRequestTests."send and zone encode their argument and flags as one sorted line"`, `CommandResolverTests."send 3 resolves to sendFrontWindow and zone 2 to putFrontWindowInZone"`, `CommandResolverTests."send or zone with no front window is refused"`, `CommandResolverTests."zone past the layout gives no such zone with the zone numbers"`, `CommandResolverTests."zone and send during show all are refused"`, `CommandResolverTests."send to an unnumbered workspace is refused"`, `CommandResolverTests."send to an unknown workspace names it before the front window is checked"`, `CommandResolverTests."send to the window's own workspace answers changed false"`, `KokoCommandHelpTests`, `CommandResolverTests."zone below 1 gives no such zone"`, `EngineRequestTests."koko zone 1 --window front snaps the front window and answers after the write"`, `EngineRequestTests."koko send 2 --window front sends the front window and answers after the write"`, `SendTests`, `PutInZoneTests` (the rules the resolver mirrors)

### send and zone by window key

`core` · `tested` · `multi-display`

```
koko send <workspace> --window <key> [--dry-run] [--if-rev <revision>] [--json]
koko zone <n> --window <key> [--seat] [--dry-run] [--if-rev <revision>] [--json]
```

With `--window`, both commands act on the window with that key instead of the front window: `windows[].key` in `koko state`, the window key's raw value. The window does not have to be in front, and it may be parked. Neither command moves the keyboard focus, so the terminal or script that ran it keeps it. Agents should prefer this form to `--window front`, which acts on whatever koko last saw focused. The key is a whole number of 1 or more in plain digits; a missing value or anything else but `front` (`x`, `0`, `07`, `Front`) is a usage error (exit 2) decided before any connection, "koko: send needs a window key of 1 or more: x" (or "zone …"). `--display` stays a usage error, with or without `--window`. The client adds `"window":<key>` to the request line; with `--window front` the key is left out and the commands behave as above.

The app (`CommandResolver.resolveSend(window:workspace:in:)`, `resolveZone(_:window:in:)`) checks, in this order, with no busy check:

1. The key: one koko does not track is `no_such_window`, "No window <key>", with every tracked key as a choice (decimal strings, ascending).
2. A window left alone is `refused`, "window <key> is left alone".
3. For `send`, the workspace, by any [selector](#workspace-and-display-selectors), `id:<n>` included, so an unnumbered workspace can be reached: `no_such_workspace` or `ambiguous` as for `switch`. A send to the workspace the window is already in sends no event and replies `ok: true, changed: false`.
4. For `zone`, in the rule's order: show all is `refused`, "show all is on; run koko show-all --off first" (`send` refuses show all before the window key); a window whose workspace no display shows is `refused`, "window <key> is not shown; switch to its workspace first", since a zone of a layout nobody sees would not show the result; a layout with fewer than n zones on the display that shows the window's workspace is `no_such_zone`, with the zone numbers there as choices.

Otherwise the app sends `sendWindow(key, to:)` or `putWindowInZone(key, zone:)`. `sendWindow` moves the membership the way ⌃⌥⌘⇧ and a digit moves the front window's (see [Sending the front window](send-and-hotkeys.md#sending-the-front-window)), with no focus step: a window leaving a shown workspace for a hidden one is parked at its display's corner; one joining a workspace that a display shows is restored there, at its frame mapped onto that display or at its seat's zone there, and a parked window comes back that way too; one moving between two hidden workspaces changes membership only and stays parked. The placement in the target is the target's seat for the window's app, else a free placement at the window's frame (its last shown frame when parked). A send changes no seat, in the source or the target. If the sent window is the one with the keyboard, for example an agent sending its own terminal to a hidden workspace, it is parked and keeps the keyboard.

`putWindowInZone` snaps the window into zone n of its own workspace's layout on the display that shows it, whichever display that is, as ⌃⌥⌘ and F-n does (OQ-12); it seats its app in that zone only with `--seat` (see [koko zone](#koko-zone)), or in build mode when that display is the build display. Nothing is focused, so a window snapped into a zone that already holds windows, outside an accordion, can stay behind them: nothing raises it. That is the cost of keeping the keyboard. A `zone` on a window already in zone n (with `--seat`, with its app seated there too) replies `changed: false`, since the revision does not move; the event still goes through, so a window that drifted is restored to its zone frame.

The reply's `display` is the display that shows the window after the command, or null when it ends up parked. For `send` that is the display that shows the target workspace; when none does, it is null. For `zone` it is the display that shows the window's workspace. The resolver works it out before the events run. A `send` whose window lands on a display other than its own (`TrackedWindow.display`) has the HUD's "<bundle id> moved to <display name>" in `messages` once, also for a dry run, and on a real run the HUD shows it; a send to a hidden workspace or to the window's own workspace has none. A `send` into a workspace that seats the window's app also has the "<bundle id> went to zone <n> (seat) of <workspace name>" line, after the moved line, as for `--window front` (see [koko send](#koko-send)). `acted` names the window and, for `send`, the target workspace, for `zone` the window's own.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`windowKey`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveSend(window:workspace:in:)`, `resolveZone(_:window:in:)`), `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` (`sendWindow`, `move`, `displayAfterSend`), `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift` (`putWindowInZone`, `zoneTarget`), `CommandParserTests."send and zone take --window with a key, and a missing or non-numeric key is a usage error"`, `CommandRequestTests."send and zone encode their argument and flags as one sorted line"`, `CommandResolverTests."an unknown key gives no such window with the tracked keys"`, `CommandResolverTests."a left-alone window is refused for send and zone"`, `CommandResolverTests."zone for a window in a hidden workspace is refused"`, `CommandResolverTests."zone with a key past the layout gives no such zone, and during show all is refused"`, `CommandResolverTests."send with a key reaches an unnumbered workspace by id and names the display the window ends on"`, `CommandResolverTests."send with a key to the window's own workspace answers changed false"`, `SendTests."sendWindow from a shown workspace to a hidden one parks the window and produces no focus"`, `SendTests."sendWindow on fixture A to the workspace the AW shows restores the window on the AW"`, `SendTests."sendWindow between hidden workspaces keeps the window parked"`, `SendTests."sendWindow during show all parks nothing and still restores on another display"`, `SendTests."sendWindow to the window's own workspace, an unknown key or a left-alone window changes nothing"`, `PutInZoneTests."putWindowInZone snaps a window that is not in front, seats its app only with seats, and focuses nothing"`, `PutInZoneTests."putWindowInZone leaves a left-alone window, a hidden workspace's window and show all alone"`, `PutInZoneTests."putWindowInZone on fixture A snaps a window of the AW's workspace into the AW's zone while focus stays on the MacBook"`, `PutInZoneTests."putWindowInZone past the layout says No zone n"`, `SeatsTests."koko zone --seat places and seats outside build mode, by key and in front, and the app's next window opens in that seat"`, `CommandParserTests."send and zone take --window with a key, and a missing or non-numeric key is a usage error"` (`--seat`), `CommandRequestTests."send, zone and focus encode their argument and flags as one sorted line"` (`"seat":true`), `CommandResolverTests."zone --seat sends the snap with seating and names the active variant it seats"`, `EngineRequestTests."koko zone with a window key and --seat places the window, seats its app and names the variant"`, `KokoCommandHelpTests`, `EngineRequestTests."koko zone with a window key restores that window at the zone's frame"`, `EngineRequestTests."koko send with a window key to a hidden workspace parks it and answers display null"`, `RandomSequenceTests` (`windowSends`, `windowZonePuts`), `EngineRandomSequenceTests` (`koko send --window`, `koko zone --window`). Not checked on the real Mac: release gate item 8.

### koko focus

`core` · `tested` · `multi-display`

```
koko focus <window-key> [--dry-run] [--if-rev <revision>] [--json]
```

It raises the window with that key and activates its app, so the window an agent arranged with `send --window` or `zone --window` (which move no focus) is the one the owner sees. The key is `windows[].key` in `koko state`, the window key's raw value, as for `--window`. The window's own display is used, whichever display has the focus.

A usage error (exit 2) is decided before any connection: a missing key ("focus needs a window key"), a key that is not a whole number of 1 or more in plain digits ("focus needs a window key of 1 or more: abc"; `-3` reads as a flag), a second key ("focus takes one window key: 12 13"), `--display` (the window's own display is used), `--window` (the key is positional), any other unknown flag such as `--yes` (each gives "unknown option for focus: <flag>"), and `--if-rev` with no value. `--json`, `--dry-run` and `--if-rev` go in any order around the key.

The app (`CommandResolver.resolveFocus(window:in:)`) checks, in this order, with no busy check (see [Busy states](#busy-states-a-command-does-what-its-hotkey-would)):

1. A key koko does not track is `no_such_window` (exit 3), "No window <key>", with every tracked key as a choice (decimal strings, ascending), as for `--window`.
2. A window left alone (minimized, its app hidden, or native fullscreen) is `refused` (exit 4), "window <key> is left alone".
3. A window that is not shown is `refused` (exit 4), "window <key> is not shown; switch to its workspace first". That is a window of a workspace no display shows, outside show all: during show all every window is shown, so a window of a hidden workspace can be focused. The resolver tests the window's visibility, the test the core rule makes, so a request that passes never becomes a silent no-op.

Otherwise the app sends `focusWindow(key)`, which returns one focus effect (a raise, then the app's activation) and changes no state. The reply:

```json
{"acted":{"window":{"app":"com.apple.Notes","key":2}},"app":"0.4.0 (57)","changed":false,"display":"D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0","dryRun":false,"ended":[],"focusOnly":true,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}
```

- `changed: false` is the normal answer, not a no-op: the event changes no state and the focus is not in the revision, so `revision` is the one the request saw, and an agent that chains `--if-rev` passes it on unchanged.
- `focusOnly` is true, `display` is the key of the window's display (`TrackedWindow.display`), `messages` is empty, `workspace` is null and `acted` names the window alone.
- A window that already has the keyboard gets the same reply, and the focus is still sent: a raise is harmless, and koko cannot know that the window it last saw focused is still in front.
- `--dry-run` handles the event on a copy, focuses nothing and replies as the real run would: it checks only the refusals.
- A stale `--if-rev` is `revision_conflict` (exit 5), and nothing is focused.

No terminal protection: `koko focus` on the agent's own terminal window is accepted.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseFocus`, `wholeNumber`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveFocus(window:in:)`), `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (`focusWindow`, `isShown`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`reply(to:app:)`), `FocusWindowTests."focusWindow on a shown window returns one focus effect and changes no state"`, `FocusWindowTests."focusWindow on a parked, left-alone or unknown window changes nothing and returns no effect"`, `FocusWindowTests."focusWindow during show all focuses a window of a hidden workspace"`, `FocusWindowTests."focusWindow while building focuses the window and keeps build mode"`, `FocusWindowTests."focusWindow on fixture A focuses the AW2724HF's window, and the activation that follows moves the focused display there"`, `CommandParserTests."focus takes one window key and the mutation flags"`, `CommandParserTests."focus --help prints the help and never asks the app"`, `CommandParserTests."focus without a whole-number key, with a second key, --display or --window is a usage error"`, `CommandRequestTests."send, zone and focus encode their argument and flags as one sorted line"`, `CommandResolverTests."focus resolves a shown window to focusWindow with its display and focusOnly"`, `CommandResolverTests."focus refuses an unknown, left-alone or hidden window as listed"`, `CommandResolverTests."focus during show all resolves a window of a hidden workspace"`, `EngineRequestTests."koko focus calls the window system's focus and replies focusOnly with the window's display"`, `EngineRequestTests."a dry-run koko focus calls nothing and replies as the real run would"`, `EngineRequestTests."koko focus on a window of a hidden workspace is refused and calls nothing"`, `RandomSequenceTests` (`windowFocuses`), `EngineRandomSequenceTests` (`koko focus`). Multiple displays: core-tested on fixture A, resolver-tested on fixture A, Engine-tested on one display. Not yet run: the hand check from a terminal on arrangement A, release gate item 8.

### koko focus moves the keyboard on purpose

`core` · `tested`

Every other command keeps the keyboard where it is, or moves it the way its hotkey does. `koko focus` exists to move it: the keyboard leaves the terminal or script that ran it and goes to the window. So an agent runs it last, once `koko state` shows the arrangement it meant.

- The focus is carried out after the reply, like every effect, and the executor keeps only the newest focus: a later `send --window`, `zone --window` or switch that restores or parks the same window, or any later focus, drops a `koko focus` not carried out yet.
- The core records nothing at once. macOS can refuse the activation (activation is cooperative) or the raise can fail, which is only logged. When macOS reports the focus, the `activated` event takes its shown-window branch and does the bookkeeping, as after a click: the window becomes its workspace's most recently focused member and the focused window, and its display the focused display. No switch, restore or park follows.
- Until that report, which comes after the reply, `koko state`'s `focusedDisplay` and the front window that `send` and `zone` use with `--window front` still name the old focus.
- The read model has no focused-window field, so `koko state` cannot confirm that the window came forward; only `focusedDisplay` changes, and only when the window is on another display. This is part of [the verify gap](#the-verify-gap).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (`activate`, `focusWindow`), `Sources/KokoPlatform/Engine/EffectDispatcher.swift` (`carryOut`, coalescing), `FocusWindowTests."focusWindow on fixture A focuses the AW2724HF's window, and the activation that follows moves the focused display there"`, `EngineDispatchTests."a newer focus in one app drops the pending focus of another app"`, `EngineRequestTests."koko focus calls the window system's focus and replies focusOnly with the window's display"`. Whether macOS brings the window forward from a terminal that has the keyboard is not checked: release gate item 8.

### koko focus-display

`core` · `tested` · `multi-display`

```
koko focus-display <display> [--dry-run] [--if-rev <revision>] [--json]
```

It gives the keyboard to a display: the display becomes the focused display, and its front window is focused, as after a switch to the workspace it shows (`focusEffect(on:)`: the workspace's most recently focused member when it is shown, else its shown member with the lowest window key), or koko is activated when it shows no window. It is the hotkey's focus-only move without the switch, for an agent that wants to go to the display a refused `koko switch` named. The display is the operand, any [selector](#workspace-and-display-selectors) `--display` takes: `focused`, `main`, a reading-order ordinal or a key. It is required, so it is never the focused display by default. The client sends `{"command":"focus-display","display":…,"dryRun":…,"ifRevision":…,"protocol":1}`.

A usage error (exit 2) is decided before any connection: a missing display ("focus-display needs a display"), a second one ("focus-display takes one display: main 2"), `--display` and any other unknown flag (each "unknown option for focus-display: <flag>"), and `--if-rev` with no value. A display that is not connected is `no_such_display` (exit 3), with the connected keys as choices.

The app sends `focusDisplay(display)`. Its rule sets the focused display and returns the focus alone: it ends no mode (show all, build mode and the name prompt stay), parks and restores nothing, and changes no `shown` or `previous`. As a switch does, it forgets a click on the bare desktop before it, so koko's own activation on a display with no window keeps the focus there. No busy state refuses it. The reply:

```json
{"acted":{},"app":"0.4.0 (57)","changed":false,"display":"D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0","dryRun":false,"ended":[],"focusOnly":true,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}
```

- `changed: false` is the normal answer: the focused display is not in the revision, and nothing else changes.
- `focusOnly` is true, `display` is the key of the display named, `messages` is empty, `workspace` is null and `acted` is `{}`.
- The display that already has the focus gets the same reply, and its front window is focused again.
- `--dry-run` focuses nothing and replies as the real run would; a stale `--if-rev` is `revision_conflict` (exit 5).

Like `koko focus`, it moves the keyboard away from the terminal that ran it (see [koko focus moves the keyboard on purpose](#koko-focus-moves-the-keyboard-on-purpose)).

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseFocusDisplay`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveFocusDisplay(display:in:)`), `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`focusDisplay`, `focusEffect(on:)`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`reply(to:app:)`), `FocusDisplayTests."focusDisplay focuses that display's front window and changes nothing else"`, `FocusDisplayTests."focusDisplay during show all keeps show all and moves no window"`, `FocusDisplayTests."focusDisplay in build mode keeps build mode on its display and moves no window"`, `FocusDisplayTests."focusDisplay on a display that shows no window activates koko"`, `FocusDisplayTests."focusDisplay on a display that is not connected changes nothing"`, `CommandParserTests."focus-display takes one display selector and the mutation flags"`, `CommandParserTests."focus-display without a display, with a second one or with --display is a usage error"`, `CommandRequestTests."focus-display encodes its display and flags as one sorted line with the switch keys"`, `CommandResolverTests."focus-display resolves each kind of selector to focusDisplay with that display and focusOnly"`, `CommandResolverTests."focus-display during show all and in build mode resolves as in the normal view"`, `CommandResolverTests."focus-display of a display that is not connected gives no such display with the connected keys"`, `EngineRequestTests."koko focus-display focuses that display's front window, moves none and replies focusOnly with it"`, `EngineRequestTests."a dry-run koko focus-display calls nothing and replies as the real run would"`, `EngineRequestTests."koko focus-display during show all keeps show all and moves no window"`, `EngineRequestTests."koko focus-display of a display that is not connected is no such display with the choices"`, `KokoCommandHelpTests`, `EventLogLineTests."a focus of a display gives its key, and no shown when shown stays"`, `RandomSequenceTests` (`displayFocuses`), `EngineRandomSequenceTests` (`koko focus-display`). Multiple displays: core-, resolver- and Engine-tested on arrangement A. Not checked by hand.

### koko rename

`core` · `tested`

```
koko rename <workspace> <name> [--dry-run] [--if-rev <revision>] [--json]
```

`koko rename` does what the panel's rename does (see [Workspace names may repeat](workspaces.md#workspace-names-may-repeat)): the core's `rename(id, to: name)`. It takes exactly two operands, the workspace (any [selector](#workspace-and-display-selectors): `1`...`9`, `id:<n>`, a name) and the name; quote a name with spaces. An argument that starts with `-` is read as an option, so a name like `-wip` goes after `--`: every argument after `--` is an operand, even `--help` (`koko rename 2 -- -wip`). A missing name, a third operand, a name that is blank once whitespace and newlines are trimmed, or one of ASCII digits only once trimmed (`3`, ` 12 `; see [Names of digits only](#names-of-digits-only)) is a usage error (exit 2) decided before any connection, also with `--dry-run`, "koko: rename needs a name" for the blank and missing cases and "koko: a workspace name cannot be only digits: 12" for the digits. The client sends `{"command":"rename","dryRun":…,"ifRevision":…,"name":…,"protocol":1,"workspace":…}` with the name as typed; the core trims it and never changes the number. A blank name that reaches the app anyway (a raw socket request) is `refused`, "rename needs a name". As the panel's rename does, renaming the workspace the name prompt asks about closes the prompt.

Renaming a workspace to the name it already has changes nothing, so the reply is `ok: true, changed: false`. The reply's `display` is null, and `rename` takes no `--display` (a usage error). `acted` names the workspace with the name it had before the rename. The core does not refuse a name another workspace has: names may repeat, and a later name selector that matches both answers `ambiguous` with their `id:` selectors.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseRename`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveRename`), `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift` (`rename`), `CommandParserTests."rename needs a name that is not blank"`, `CommandParserTests."a workspace or variant name of digits only is a usage error, also with --dry-run, and any other is sent"`, `CommandParserTests."rename sends the name as typed and show-all takes only the mutation flags"`, `CommandRequestTests."rename, delete and show-all encode their arguments and flags as one sorted line"`, `CommandResolverTests."rename resolves to rename with the workspace id"`, `CommandResolverTests."rename of an unknown workspace or to a blank name is refused"`, `CommandResolverTests."a name is matched without case and a shared name is ambiguous"`, `EngineRequestTests."koko rename to the name it has answers changed false"`

### koko renumber

`core` · `tested`

```
koko renumber <workspace> <n> [--dry-run] [--if-rev <revision>] [--json]
```

`koko renumber` is the CLI form of the reorder (see [A reorder gives the workspace the next number](workspaces.md#a-reorder-gives-the-workspace-the-next-number)) with the number named: the workspace (any [selector](#workspace-and-display-selectors)) takes workspace number n, from 1 to 9 (workspace-move-swap Issue 04, owner decision 6, 2026-11-25). The workspace that held n takes the workspace's old number; when n is free, no other workspace changes. A workspace with no number takes n too, and the one that held n is left with none (the MVP 05 rule). It takes no `--display`: the rule acts on a workspace, not a display.

The client needs two operands and an n of plain digits from 1 to 9; anything else is a usage error (exit 2) decided before any connection, also with `--dry-run`: "renumber needs a workspace", "renumber needs a number", "renumber takes a workspace and a number: 2 3 4", "renumber needs a number from 1 to 9: 10" (also for `0`, `03`, `three`), and "unknown option for renumber: --display". It sends `{"command":"renumber","dryRun":…,"ifRevision":…,"number":3,"protocol":1,"workspace":…}`. A number outside 1 to 9 that reaches the app anyway (a raw socket request) is `refused`.

The app resolves the workspace (`CommandResolver.resolveRenumber`; an unknown one is `no_such_workspace` with the choices, a shared name `ambiguous`), then:

1. **It has n already.** No events, and the reply says `changed: false`.
2. **Otherwise.** The app sends `renumberWorkspace(id, to: n)`, the rule ⌃⌥⌘→ and ⌃⌥⌘← share. A default name follows the number ("Workspace 2" becomes "Workspace 4") and a name the owner gave is kept. With no number, the default is "Workspace 10" and up: an unnumbered "Workspace 10" that takes n becomes "Workspace n", and a "Workspace n" left with no number takes the lowest free "Workspace 10" and up, so `koko renumber "Workspace 10" 3` leaves "Workspace 3" on 3 and "Workspace 10" unnumbered. What `settings.json` keeps by number follows the workspace, written by the Engine in the same step: the app rules and the preferred display of each number go to the other number, and those of a number whose workspace is left with no number are dropped, as are the leftovers on a free number an unnumbered workspace takes; the variants follow as the settings' copy is rebuilt by number. No window moves and no display changes what it shows. The HUD and the reply's `messages` name each change by the names before it: "Workspace 2 is now 4 · Workspace 4 is now 2", "Code is now 7", or "Scratch is now 3 · Workspace 3 now has no number".

The reply's `display` is null, `focusOnly` is false, `workspace` is null and `acted` names the workspace given, with the number and name it had before. A dry run replies the same `changed` and `messages`, and changes and writes nothing. No busy state refuses it.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseRenumber`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveRenumber`), `Sources/KokoCore/Workspace/WorkspaceState+Reorder.swift` (`renumberWorkspace`), `Sources/KokoCore/Settings/AppRule.swift` (`renumbered`), `Sources/KokoPlatform/Engine/Engine+Settings.swift` (`renumberRuleSettings`), `RenumberWorkspaceTests`, `CommandParserTests."renumber takes a workspace, a number from 1 to 9 and the mutation flags"`, `CommandParserTests."renumber with a number that is not 1 to 9, a missing operand or a flag it does not take is a usage error"`, `CommandRequestTests."renumber encodes its workspace, its number and its flags as one sorted line"`, `CommandResolverTests."renumber resolves to renumberWorkspace with the workspace id and names it"`, `CommandResolverTests."renumber to the number the workspace has resolves to no events"`, `CommandResolverTests."renumber of an unknown workspace lists the choices, and a number outside 1 to 9 is refused"`, `EngineRequestTests."koko renumber exchanges the numbers and writes the rules, preferred displays and variants of both"`, `EngineRequestTests."a dry-run renumber says what it would do and writes no settings"`, `EngineRequestTests."koko renumber to the number the workspace has replies changed false"`, `EngineRequestTests."koko renumber of an unknown workspace names the workspaces there are"`, `EngineRequestTests."an unnumbered workspace renumbered into a held number drops that number's rule and preference"`, `EngineRequestTests."an unnumbered workspace renumbered into a freed number drops the rule and preference left on it"`. Multiple displays: no display involved; core and Engine tests only.

### koko delete

`core` · `tested` · `multi-display`

```
koko delete <workspace> --yes --display <display> --into <workspace> [--dry-run] [--if-rev <revision>] [--json]
```

`koko delete` does what the menu's Delete does after its alert (see [Delete ▸ deletes any workspace after a confirmation](workspaces.md#delete--deletes-any-workspace-after-a-confirmation)), except that the windows go where `--into` says: the core's `delete(id, display:, into:)`. `--into <workspace>` is required (crossings-and-rules Issue 05, owner decision 5, 2026-11-25): it names the workspace the deleted one's windows join, any selector, shown or hidden. Without it, also with `--dry-run`, it is a usage error (exit 2), "koko: delete needs --into <workspace>", and the client never connects; so is an `--into` that is the same selector as the workspace, in any case, "koko: delete --into names the workspace being deleted: 3". `--yes` is the confirmation, so the app's alert is not shown. Without `--yes` and without `--dry-run`, it is a usage error (exit 2), "koko: delete needs --yes", and the client never connects; `--dry-run` goes through with or without `--yes`. `--yes` belongs to `delete` and `variant-delete` alone: on any other command it is an unknown option. `--yes` does not travel: the client sends `{"command":"delete","display":…,"dryRun":…,"ifRevision":…,"into":…,"protocol":1,"workspace":…}`.

The app (`CommandResolver.resolveDelete`) refuses show all first (see [Show all refuses the commands that would move windows](#show-all-refuses-the-commands-that-would-move-windows)), then resolves the display (required, as for `switch`), then the workspace, then `--into` (`no_such_workspace` or `ambiguous`, as any selector), and always sends the resolved, connected display, never nil. An `--into` that resolves to the deleted workspace through another selector (`delete 3 --into id:3`) is `refused` (exit 4), "delete --into names the workspace being deleted: id:3". Then it asks `deleteDestination(of:on:)`, which still decides what a display showing the deleted workspace switches to, and which is nil, refusing the delete, in these cases:

1. An unknown workspace is `no_such_workspace`, before the next check.
2. With no more workspaces than connected displays, the delete is `refused` (exit 4), "koko keeps at least one workspace per display" (OQ-5).
3. While a new workspace's name prompt is open, the workspace its Cancel returns to (the build display's `previous`) is `refused`, "the name prompt is open; name or cancel the new workspace first", and so is another display's workspace when that one is the only hidden workspace left to take its place. The CLI has no busy check, so it reaches this case where the menu disables the row. `--into` may name that workspace: its windows join it and it stays hidden, so Cancel still returns to it.

The windows join the `--into` workspace with the placements the menu's delete gives them (a free placement at each window's frame, or last shown frame, on its own display). Into a workspace a display shows, they are restored there, mapped into that display when they were on another one; into a hidden workspace they stay parked, or are parked when they were on screen. A display that shows the deleted workspace switches as the menu's delete switches it: to its `previous` when no display shows that one, else to the lowest-numbered hidden workspace. `--display` decides only the keyboard: when it is that display, the switch focuses as a switch does; otherwise nothing is focused and the focused display stays. Deleting a hidden workspace switches no display, so `--display` changes nothing there but must still name a connected display. It is kept rather than dropped, since without it the keyboard would follow an inferred display.

On success, and in a dry run, `messages` starts with "2 windows moved to Code" ("1 window", "0 windows"), counting the deleted workspace's tracked windows and naming the `--into` workspace. It is a command-layer line: the HUD never shows it. The reply's `display` is the delete's display, `changed` is true, and `acted` names the deleted workspace.

A delete removes what `settings.json` keeps by the deleted workspace's number, so a workspace created later with that number inherits nothing (crossings-and-rules Issue 03, owner decision 3, 2026-11-25): its app rules, its preferred display in every profile and its `variants` entry. The Engine writes them in the same step as the delete, whichever way the delete came (`koko delete`, or the alert that the menu's Delete and the build panel's Delete workspace… open), and hands the new values to the core (`appRulesChanged`, `displayProfilesChanged`). The reply's `messages` list each removal after the "N windows moved to …" line, from the settings: "removed rule com.tinyspeck.slackmacgap → 3" for each rule on the number, in the settings' order, then "removed preferred display externo 01 for 3 in trabalho" for each profile that has one, in profile order. A dry run lists the same lines and writes nothing. A workspace with no number has none of them, so its delete removes nothing and adds no line. The menu's alert does not list them.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseDelete`, `MutationFlags`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveDelete`), `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift` (`deleteDestination`, `delete(_:into:on:)`), `CommandParserTests."delete without --yes is a usage error, with --dry-run it is not"`, `CommandParserTests."delete with --yes or --dry-run parses"`, `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"`, `CommandResolverTests."a delete koko refuses gives the reason"`, `CommandResolverTests."a delete of an unknown workspace is no such workspace, before the refusal"`, `CommandResolverTests."a delete sends the workspace --into names and counts the windows that join it"`, `CommandResolverTests."a delete into an unknown workspace is no such workspace, and into itself is refused"`, `EngineRequestTests."koko delete moves the windows into the workspace --into names and answers after the write"`, `DeleteTests` (the `--into` cases), `KokoCommandHelpTests`, `CommandResolverTests."a delete lists the rules and the preferred display it removes, from the settings"`, `EngineRequestTests."koko delete writes the settings without the number's rules, preferred display and variants"`, `EngineRequestTests."a dry-run delete lists what it would remove and writes no settings"`, `EngineRequestTests."the menu alert's delete removes the number's rules and preferred display too"`, `Sources/KokoPlatform/Engine/Engine+Settings.swift` (`renumberRuleSettings`), `DeleteTests`, `DeleteConfirmationModelTests` (the rule that picks what the deleted workspace's display switches to)

### koko show-all

`core` · `tested`

```
koko show-all [--off] [--dry-run] [--if-rev <revision>] [--json]
```

`koko show-all` does what the menu's Show All Windows row does outside show all (see [Show all](switching-and-show-all.md#show-all)): the core's `showAll`, which restores every parked window at its last shown frame. It takes no operand and no `--display` (both usage errors), the reply's `display` is null and its `acted` is `{}`. The first `show-all` replies `changed: true`, because show all is in the read model (`showingAll`) and so in the revision. Running it while show all is on sends no event and is `ok: true, changed: false`: the core's `showAll` toggles, as ⌃⌥⌘0 does, so the resolver (`CommandResolver.resolveShowAll`) sends it only when it changes the view. The menu row and ⌃⌥⌘0 send it as it is, so during show all they end show all, as `--off` does.

`koko show-all --off` ends show all: the client adds `"off":true` to the request line (only when given), and the app sends the same `showAll` event, whose `endShowAll` rule parks the other workspaces' windows again on every display and gives the keyboard to the focused display's front window, never to a window it just parked (see [How show all ends](switching-and-show-all.md#how-show-all-ends)). It replies `changed: true` and `"ended":["showAll"]`, a dry run too. Outside show all it sends no event and replies `ok: true, changed: false`. `--off` is a usage error on any other command ("unknown option for switch: --off").

While building, `koko show-all` is `refused` (exit 4) with "build mode is on; finish it first (⌃⌥⌘M)" and sends no event, as ⌃⌥⌘0 is refused with a HUD: build mode ends only when asked (see [Build mode ends only when asked](build-mode-and-templates.md#build-mode-ends-only-when-asked)). `koko show-all --off` while building sends no event and replies `changed: false`.

#### Show all refuses the commands that would move windows

During show all, every command that would move windows is `refused` (exit 4), with and without `--dry-run`, and sends no event, so show all stays on and nothing moves: `{"app":"0.4.0 (57)","error":{"choices":[],"code":"refused","message":"show all is on; run koko show-all --off first"},"ok":false,"protocol":1,"revision":"68444:13"}`. The commands are `switch`, `move-workspace`, `swap`, `new`, `delete`, `send` (`--window front` and `--window <key>`) and `zone` (both forms), which refuse it before any selector except `zone --window`, which names an unknown window first; and `template`, `variant` and a `variant-delete` of the active variant, for a workspace a display shows (a hidden one goes ahead, see [Workspace-scoped commands](#workspace-scoped-commands)). The rest move no window and go ahead: `focus`, `focus-display`, `state`, `ping`, `templates`, `rules`, `rename`, `renumber`, `save`, `variant-add`, `variant-rename`, another variant's `variant-delete`, `seat`, `unseat`, `rule-set`, `rule-remove` and `prefer`. The hotkeys and menu rows are not refused: they still end show all, and the HUD says "Show all ended" (owner, 2026-11-25).

Multi-display: the refusals are resolver-tested on fixture A and Engine-tested on arrangement A; `--off` re-asserts every display. Not hand-checked on two monitors.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseShowAll`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveShowAll`, `showAllRefusal`), `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift` (`endShowAll`), `CommandParserTests."rename sends the name as typed and show-all takes --off and the mutation flags"`, `CommandParserTests."delete without --yes is a usage error, with --dry-run it is not"` (the show-all and `--off` rows), `CommandRequestTests."rename, delete and show-all encode their arguments and flags as one sorted line"`, `CommandResolverTests."show-all and show-all --off send showAll only when it changes the view"`, `CommandResolverTests."show-all while building is refused, and show-all --off changes nothing"`, `CommandResolverTests."a command that would move windows resolves in the normal view and is refused during show all"`, `EngineRequestTests."koko show-all restores every parked window, a second show-all changes nothing, and --off ends it once"`, `EngineRequestTests."a command that would move windows during show all is refused, names the way out and sends no event"`, `KokoCommandHelpTests`

### koko new

`core` · `tested` · `multi-display`

```
koko new [--name <name>] --display <display> [--dry-run] [--if-rev <revision>] [--json]
```

`koko new` creates a workspace and shows it at once on the display it names (`--display`, required, any [display selector](#workspace-and-display-selectors)), through the core's `createWorkspace(name:display:)`. It opens no name prompt and does not enter build mode; ⌃⌥⌘N and the menu's New workspace keep both (see [A new workspace takes the lowest free number and an empty desk](workspaces.md#a-new-workspace-takes-the-lowest-free-number-and-an-empty-desk)).

- The workspace is minted as ⌃⌥⌘N mints one: the lowest number from 1 to 9 that no workspace has, or no number when all nine are taken (OQ-7), and a copy of the Halves layout with no members.
- Its name is `--name` trimmed of surrounding whitespace and newlines. Without `--name` it is "Workspace n" after its number, or the lowest free "Workspace n" from 10 up for an unnumbered one. The core does not refuse a name another workspace has: a later name selector that matches both answers `ambiguous`.
- The display then shows it with the effects of a switch to it: the workspace the display showed becomes its `previous` and its windows are parked, build mode and an open name prompt end when it is the build display (the prompted workspace stays, as for any switch) and stay on when it is another display, the display becomes the focused display, and with no member to focus koko is activated. The other displays keep their workspaces.

It takes no operand. An operand, an unknown flag, a missing `--display`, `--name` or `--display` without a value, a `--name` that is blank once trimmed, or one of ASCII digits only once trimmed (see [Names of digits only](#names-of-digits-only)) is a usage error (exit 2) decided before any connection, also with `--dry-run`, "koko: new needs a name that is not blank" for the blank name and "koko: a workspace name cannot be only digits: 3" for `--name 3`. An argument that starts with `-` is read as the next flag, so `--name` cannot take a name that starts with `-`. The client sends `{"command":"new","display":…,"dryRun":…,"ifRevision":…,"name":…,"protocol":1}`, with `ifRevision` and `name` left out when not given and the name as typed. A display that is not connected is `no_such_display`; the app always sends the resolved, connected display to the core. While the name prompt of ⌃⌥⌘N is open, `koko new` on a display other than the build display is `refused` with "build mode is on; finish it first (⌃⌥⌘M)", as ⌃⌥⌘N there is: there is one name prompt, on the build display.

The reply's `display` is the display used, and its `workspace` is `{"id","name","number"}` of the new workspace, `number` null for an unnumbered one: the workspace in the state after the event whose id was not in the state before (`CommandReply.Workspace.added(before:after:)`, set through the Engine's `refine`). A `--dry-run` creates nothing and replies with the id, number and name the workspace would get, which a real run then gets: the dry run handles the event on a copy of the state, which mints the same id. `acted.workspace` is that same workspace.

```json
{"acted":{"workspace":{"id":2,"name":"Mail","number":2}},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"ended":[],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:2","workspace":{"id":2,"name":"Mail","number":2}}
```

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`createWorkspace(named:on:)`), `Sources/KokoCore/Command/CommandParser.swift` (`parseNew`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveNew`, `CommandReply.Workspace.added(before:after:)`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (the `new` branch), `NewWorkspaceTests."createWorkspace shows a named workspace on the display with no prompt and no build mode"`, `NewWorkspaceTests."createWorkspace with no name is called Workspace n with the lowest free number"`, `NewWorkspaceTests."createWorkspace past nine gives an unnumbered workspace"`, `NewWorkspaceTests."createWorkspace on fixture A shows it on the display named and the other display keeps its workspace"`, `NewWorkspaceTests."createWorkspace with no display uses the target display"`, `NewWorkspaceTests."createWorkspace naming a display that is not connected changes nothing"`, `NewWorkspaceTests."createWorkspace ends show all and an open name prompt"`, `CommandParserTests."new takes a name, a display and the mutation flags, and a blank name is a usage error"`, `CommandParserTests."a workspace or variant name of digits only is a usage error, also with --dry-run, and any other is sent"`, `CommandRequestTests."new encodes its name, display and flags as one sorted line"`, `CommandResolverTests."the workspace added since a state is found by id, and none gives nil"`, `CommandResolverTests."new resolves to createWorkspace on the chosen display"`, `CommandResolverTests."new on another display is refused while the build display's name prompt is open, and runs there"`, `EngineRequestTests."koko new answers with the new workspace's id, number and name"`, `EngineRequestTests."a dry-run koko new answers with the id and number it would get and creates nothing"`, `KokoCommandHelpTests`, `RandomSequenceTests` (`createWorkspaces`), `EngineRandomSequenceTests` (`koko new`)

### koko templates

`core` · `tested`

```
koko templates
```

`koko templates` sends `{"command":"templates","protocol":1}` and prints the templates the build-mode panel lists as a JSON array, pretty-printed with sorted keys and a trailing newline: the built-ins in `BuiltInTemplates.all` order, then the owner's in the order they were saved. Each is `{"builtIn","name","zones"}`, and `zones` uses the shape of a variant zone in `koko state` without `apps`, `{"accordion","height","number","width","x","y"}`, in layout order, `number` from 1 and `accordion` the template's mark on that zone (`"horizontal"` or `"vertical"`) or null. An agent can pick a template by its shape, or compare it with a workspace's `zones`.

```json
[
  {
    "builtIn" : true,
    "name" : "Full",
    "zones" : [
      {
        "accordion" : null,
        "height" : 1,
        "number" : 1,
        "width" : 1,
        "x" : 0,
        "y" : 0
      }
    ]
  }
]
```

The app answers it as a read between two steps of its Engine's loop, from its settings in memory, so it lists a template `koko save` has just saved; it does not read `settings.json`. It needs neither trust nor the first launch. The reply on the wire is `{"app":…,"ok":true,"protocol":1,"templates":[…]}`, and the client prints only the array; a success prints nothing on standard error. When koko is not running it exits 69, as `ping` does, and once koko is quitting the reply is `shutting_down`. `templates` always prints JSON and takes no flag: `koko templates --json` and `koko templates Halves` are usage errors.

Evidence: `Sources/KokoCore/Command/CommandReply.swift` (`TemplateEntry`, `TemplateZone`), `Sources/KokoCore/ReadModel/KokoCommand.swift` (`answer`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (the `templates` branch), `CommandReplyTests."a templates reply encodes as one sorted line"`, `CommandReplyTests."a template entry numbers its zones and carries its accordion marks"`, `CommandRequestTests."templates, template, variant and save encode as one sorted line"`, `KokoCommandTests."templates prints each template with its zones"`, `KokoCommandTests."templates with koko not running exits 69"`, `EngineRequestTests."koko save adds the display's zones as a user template and writes the settings"` (the listing after the save)

### koko template and koko variant

`core` · `tested` · `multi-display`

```
koko template <name> --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
koko variant <name|n> [--gather] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
```

`koko template` applies a template's zones to the workspace named (`--workspace`, required, a [workspace-scoped command](#workspace-scoped-commands)), as choosing it in the build-mode panel does (see [Choosing a template](build-mode-and-templates.md#choosing-a-template)), through the core's `applyTemplate(_:to:)`. It changes the active variant's layout for the current display configuration only, mints new zone ids, moves each zoned window to the new zone that overlaps its old one most and leaves free windows where they are. When a display shows the workspace, whichever display that is, the shown windows are restored there; a hidden workspace gets no restore, and its windows take the new zones the next time it is shown. `koko variant` makes a variant of that workspace the active one and arranges every window to its placement or seat, as choosing it in the panel and ⌃⌥⌘L do (see [Variants](build-mode-and-templates.md#variants)), through the core's `applyVariant(_:to:)`, with the same rule for a hidden workspace. Neither enters build mode, and neither asks for `--yes`.

Neither gathers (explicit-seats decision 3, 2026-11-25): a seated app's window in a hidden workspace stays there. `koko variant <v> --gather` (the client adds `"gather":true` to the request line only when given, so a line without it is unchanged) applies the variant and then gathers, through the core's `gather(on:)`, as the build panel's Gather does: for each app the variant seats and the workspace has no window of, one parked window of that app (the lowest window key, not left alone) is taken from a hidden workspace, never from the workspace another display shows, into its seat's zone on the display that shows the workspace, and is not focused. `--gather` of a hidden workspace is `refused` with "<workspace name> is not shown; --gather brings windows into a shown workspace". The reply's `messages` add one line per window after the zone ids line, "gathered window <key> (<app>) from <workspace name>", read from the desk once the variant is applied, also for a dry run; the HUD shows none of them. `changed` is true when a window moved, also when the variant was already the active one.

The app checks, in this order:

1. The workspace, as `koko switch` resolves it: `no_such_workspace` or `ambiguous` with the choices.
2. No busy check: build mode on any display does not refuse the command. In build mode on the display that shows the workspace, the event gives exactly the state and effects of the panel's.
3. Show all on, for a workspace a display shows, is `refused` with "show all is on; run koko show-all --off first": the core's events change nothing then, as ⌃⌥⌘L does. A hidden workspace goes ahead during show all, since none of its windows moves.
4. `template`: the name, trimmed, is matched exactly but without case against the templates `koko templates` lists, in that order. An unknown name is `no_such_template` ("No template <name>"), with every template name as a choice, in `koko templates` order.
5. `variant`: a selector of ASCII digits only is a variant number from 1, anything else a variant name matched exactly but without case (variant names are unique in a workspace ignoring case, so a variant named "2" is reached only by its number). An unknown one is `no_such_variant` ("No variant <selector>"), with the choices `"1"`...`"k"` followed by the variant names, in variant order: the `number` and `name` of the workspace's `variants` in `koko state`.

On success the reply's `display` is the display that shows the workspace, `null` when it is hidden, `acted` names the workspace (and for `variant` the variant applied, `{"number","name"}`), and `messages` holds "Zone ids changed; read koko state again.", also for a dry run. That line is the command layer's: the HUD does not show it. `changed` follows the revision: the layout, the active variant and the windows' placements are in it. The settings' copy of the variants follows the change, as after a panel choice.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift` (`applyTemplate`, `chooseTemplate`), `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift` (`applyVariant`), `Sources/KokoCore/Workspace/WorkspaceState+Seats.swift` (`gatherable(on:)`, `gather(on:)`), `Sources/KokoCore/Command/CommandParser.swift` (`parseTemplate`, `parseVariant`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveTemplate`, `resolveVariant`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift`, `GatherTests."no variant change gathers: a seated app's parked window stays in its hidden workspace"`, `CommandResolverTests."variant --gather adds the gather after the variant and a line per window it would take from a hidden workspace"`, `EngineRequestTests."koko variant gathers nothing, and with --gather it takes a seated app's parked window from a hidden workspace and lists it, dry run included"`, `CommandRequestTests."templates, template, variant and save encode as one sorted line"`, `KokoCommandHelpTests`, `BuildModeTests."applyTemplate outside build mode changes the display's zones and moves zoned windows to the overlapping zone"`, `BuildModeTests."applyTemplate in build mode on that display gives the same state as chooseTemplate"`, `BuildModeTests."applyTemplate on fixture A changes only the workspace named"`, `WorkspaceScopedEventsTests` (each event shown on the focused display, on the other display, and hidden), `BuildModeTests."applyTemplate during show all changes nothing"`, `VariantTests."applyVariant outside build mode arranges each window to its seat"`, `VariantTests."applyVariant in build mode on that display gives the same state as chooseVariant"`, `VariantTests."applyVariant during show all or with no variant at that index changes nothing"`, `CommandParserTests."template and variant take a name and the mutation flags, and templates takes none"`, `CommandResolverTests."a template name is matched without case and an unknown one lists the names"`, `CommandResolverTests."a variant is matched by number or name and an unknown one lists them"`, `CommandResolverTests."template or variant resolves with build mode on either display"`, `CommandResolverTests."template or variant of a workspace a display shows during show all, or of no workspace, is refused"`, `CommandResolverTests."template and variant of a hidden workspace resolve with no display, during show all too"`, `EngineRequestTests."koko template answers with the zone ids changed message"`, `EngineRequestTests."koko template and save reply the workspace named and the display that shows it, none when hidden, dry run included"`, `RandomSequenceTests` (`templateApplies`, `variantApplies`), `EngineRandomSequenceTests` (`koko template`, `koko variant`)

### koko save

`core` · `tested` · `multi-display`

```
koko save <name> [--overwrite] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
```

`koko save` saves the zones of the workspace named (`--workspace`, required, a [workspace-scoped command](#workspace-scoped-commands)), shown or hidden, those of its active variant for the current display configuration, with their accordion marks, as a template of the owner's named `name`, as Save as template does in the build-mode panel, with no name prompt and no build mode. The app runs it on its loop like any request: after the trust, ready and `--if-rev` checks, it calls the same save path (`UserSettings.saveTemplate`, then the write of the templates to `settings.json`). The new template appears last in `koko templates` and in the panel's picker.

With `--overwrite`, a template of the owner's with that name, ignoring case, takes the workspace's zones and marks and keeps its name and its place (`UserSettings.overwriteTemplate`), as the panel's Overwrite does without its build-mode guard. A name no template has is saved as a new template.

It moves no window and changes nothing in the read model, so the revision does not move. The reply is still `changed: true`, because a settings write counts as a change, and with `--overwrite` also when the zones were already equal, because the write happened. A `--dry-run` checks everything and saves nothing, and replies `changed: true` when the save would happen. The reply's `display` is the display that shows the workspace, `null` when it is hidden, `messages` is empty, and `acted` names the workspace whose zones were saved.

A missing name, an extra operand, an unknown flag, a missing `--workspace`, a `--display` or a name that is blank once trimmed is a usage error (exit 2) decided before any connection, "koko: save needs a name that is not blank" for the blank name. After `--`, a name that starts with `-` is a name. The app then refuses, checked in this order:

- The workspace, as `koko switch` resolves it: `no_such_workspace` or `ambiguous` with the choices.
- A blank name, which only a raw socket request can carry, is `refused` with "save needs a name".
- A workspace with no zone layout for the current display configuration is `refused` with "no zones to save".
- A name a template has, ignoring case, is `refused` with "template <name> exists", with no choices.
- With `--overwrite`, a built-in template's name is `refused` with "a built-in template cannot be overwritten" (exit 4).

Show all does not refuse it: it moves nothing.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseSave`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveSave`), `Sources/KokoPlatform/Engine/Engine+Templates.swift` (`saveTemplateReply`), `Sources/KokoPlatform/Engine/Engine+Command.swift` (`wroteSettings`), `BuildModeTests."the active zones and marks of a display are those of its shown workspace"`, `CommandParserTests."save takes a name, --overwrite and the mutation flags"`, `CommandResolverTests."save takes the zones of the workspace named, shown on either display or hidden"`, `EngineRequestTests."koko save adds the display's zones as a user template and writes the settings"`, `EngineRequestTests."koko save with a taken name or no zones is refused and writes nothing"`, `EngineRequestTests."koko save --overwrite replaces a user template in place and refuses a built-in"`, `EngineRandomSequenceTests` (`koko save`)

### koko variant-add, koko variant-rename and koko variant-delete

`core` · `tested` · `multi-display`

```
koko variant-add <name> --workspace <workspace> [--json] [--dry-run] [--if-rev <revision>]
koko variant-rename <name|n> <new-name> --workspace <workspace> [--json] [--dry-run] [--if-rev <revision>]
koko variant-delete <name|n> --yes --workspace <workspace> [--json] [--dry-run] [--if-rev <revision>]
```

They do what the build-mode panel's New variant…, Rename… and Delete… do (see [Variants](build-mode-and-templates.md#variants)), on the workspace named (`--workspace`, required, a [workspace-scoped command](#workspace-scoped-commands)), shown on any display or hidden, with no build mode needed and none entered. The verbs are flat and hyphenated because `koko variant <name|n>` already takes a name.

- `variant-add <name>` adds a copy of the active variant under the name, trimmed: every display configuration, with its zones, accordion marks, the windows' places and the seats. The copy is added last and becomes the active one. No window moves, because the copy places every window where it already is; shape it next with `koko template` or `koko zone --window`. Core event `createVariant(named:in:)`.
- `variant-rename <name|n> <new-name>` gives that variant the new name, trimmed. It keeps its place, the active variant stays active, and nothing moves. Renaming a variant to the exact name it has is `ok: true, changed: false`; its own name in another case is a change. Core event `nameVariant(_:to:in:)`.
- `variant-delete <name|n> --yes` removes that variant, with its zones and placements, in every display configuration. The variants after it move down one number. Deleting another variant keeps the active one and moves nothing. Deleting the active variant makes the first one left active and arranges the windows by it, as the panel's Delete… does: each window goes to its place there, by the deleted variant's arrangement when the first one has none for it. For a hidden workspace no window moves: they take the first variant's places the next time it is shown. It gathers nothing; `koko variant 1 --gather` does. Core event `removeVariant(_:in:)`. `--yes` stands for the panel's alert, which the app does not show.

`<name|n>` is the variant selector of `koko variant`: ASCII digits only is a variant number from 1, anything else a name matched exactly but without case. A variant named with digits only, such as "2", is reached only by its number; `variant-add` and `variant-rename` refuse such a name (see [Names of digits only](#names-of-digits-only)), but one set elsewhere can exist.

A usage error (exit 2) is decided before any connection: a missing or extra operand ("variant-add needs a name", "variant-add takes one name: …", "variant-rename needs a name or a number", "variant-rename takes a variant and a name: …", "variant-delete needs a name or a number", "variant-delete takes one name or number: …"), a name that is blank once trimmed ("variant-add needs a name", "variant-rename needs a name"), a name of ASCII digits only once trimmed, also with `--dry-run` ("a variant name cannot be only digits: 2"; see [Names of digits only](#names-of-digits-only)), an unknown flag (`--window` on all three, `--yes` on `variant-add` and `variant-rename`), a missing `--workspace` ("variant-add needs --workspace <workspace>" and so on), a `--display` ("variant-add takes --workspace, not --display"), and `variant-delete` without `--yes` and without `--dry-run` ("variant-delete needs --yes"). Quote a name with spaces, and put `--` before a name that starts with `-`. The name is sent as typed, and the core trims it.

The app checks, in this order:

1. The workspace, as `koko switch` resolves it: `no_such_workspace` or `ambiguous` with the choices.
2. No busy check: build mode on any display, the name prompt and the Engine's prompts do not refuse the commands. In build mode on the display that shows the workspace, each event gives exactly the state and effects of the panel's.
3. `variant-add`: a workspace with 9 variants is `refused` with "a workspace has at most 9 variants"; a name another variant has, ignoring case, is `refused` with "variant <name> exists" (the trimmed name, no choices).
4. `variant-rename` and `variant-delete`: an unknown selector is `no_such_variant` ("No variant <selector>"), with the choices `"1"`...`"k"` followed by the variant names, in variant order, as for `koko variant`. Then `variant-rename` refuses another variant's name with "variant <new-name> exists". `variant-delete` refuses the last variant with "a workspace keeps one variant", and the active variant of a workspace a display shows during show all with "show all is on; run koko show-all --off first", since that delete would arrange the windows; deleting another variant, or one of a hidden workspace, during show all goes ahead.

A blank name, which only a raw socket request can carry, is `refused` with "a variant needs a name".

On success the reply's `display` is the display that shows the workspace, `null` when it is hidden, `focusOnly` is false and `workspace` is null. `acted` names the workspace and the variant changed, as the desk was before the command: the one renamed or deleted, or for `variant-add` the new one, numbered after the last. `changed` follows the revision: the variants (names, the active one, and each one's zones and seats) are in it. `messages` holds "Zone ids changed; read koko state again." when `variant-delete` deletes the active variant, also for a dry run; the HUD does not show it. Every other success has `messages: []`. `settings.json`'s copy of a numbered workspace's variants follows the change, as after a panel action. A `--dry-run` writes neither file, moves no window and keeps the revision. Because the variants are in the revision, `--if-rev` guards the variant list the agent read, so a variant number taken from a stale read cannot name the wrong variant. After a delete, read `koko state` again: the numbers after it shift, and deleting the active variant changes the zone ids. No command focuses a window.

The panel's delete alert holds the variant's place: while it is open, a command can move or rename that variant, so on Delete the app deletes only if the display still shows that workspace and the variant at that place still has the name the alert named.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift` (`createVariant`, `nameVariant`, `removeVariant`, `isVariant`), `Sources/KokoCore/Command/CommandParser.swift` (`parseVariantAdd`, `parseVariantRename`, `parseVariantDelete`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveVariantAdd`, `resolveVariantRename`, `resolveVariantDelete`, `variantIndex`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift`, `Sources/KokoSpaces/VariantDeleteConfirmation.swift`, `VariantTests."each variant twin in build mode on that display gives the same state and effects as the panel's event"`, `VariantTests."variant add outside build mode copies the active variant with its seats and makes it active"`, `VariantTests."variant rename outside build mode keeps its place and the active variant"`, `VariantTests."variant delete outside build mode of the active variant arranges the windows to the first one"`, `VariantTests."variant delete outside build mode of a variant before the active one keeps the active one and moves nothing"`, `VariantTests."the twins refuse a tenth variant, a blank or taken name, the last variant and an index with no variant"`, `VariantTests."variant delete of the active variant during show all changes nothing, and of another one deletes it"`, `VariantTests."the twins on fixture A change only the workspace named"`, `WorkspaceScopedEventsTests` (each event shown on the focused display, on the other display, and hidden), `VariantTests."the panel's delete alert stays current only while its variant keeps its place and name"`, `CommandParserTests."variant-add, variant-rename and variant-delete take their names and the mutation flags"`, `CommandParserTests."variant-delete needs --yes unless it is a dry run, and a blank or missing name is a usage error"`, `CommandParserTests."a workspace or variant name of digits only is a usage error, also with --dry-run, and any other is sent"`, `CommandRequestTests."variant-add, variant-rename and variant-delete encode as one sorted line"`, `CommandResolverTests."variant-add, variant-rename and variant-delete resolve on the workspace named, shown or hidden, with build mode on either display or off"`, `CommandResolverTests."variant-add, variant-rename and variant-delete name a workspace that does not exist or is ambiguous"`, `CommandResolverTests."variant-rename and variant-delete take a number or a name, and an unknown one lists the variants"`, `CommandResolverTests."variant-add refuses a taken name and a tenth variant"`, `CommandResolverTests."variant-rename refuses another variant's name and allows its own in another case"`, `CommandResolverTests."variant-delete refuses the last variant, and the active one during show all"`, `CommandResolverTests."variant-delete of the active variant says zone ids changed, and every other success says nothing"`, `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"`, `EngineRequestTests."variant-add writes the variants copy once and moves the revision"`, `EngineRequestTests."variant-delete of the active variant restores the windows to the first and says zone ids changed"`, `EngineRequestTests."variant-rename to the name it has answers changed false"`, `RandomSequenceTests` (`cliVariantAdds`, `cliVariantRenames`, `cliVariantDeletes`), `EngineRandomSequenceTests` (`koko variant-add`, `koko variant-rename`, `koko variant-delete`). The alert's re-check is AppKit code no test drives; the pure check it calls is tested.

### seat and unseat

`core` · `tested` · `multi-display`

```
koko seat <bundle-id> <n> [--variant <name|n>] --workspace <workspace> [--json] [--dry-run] [--if-rev <revision>]
koko unseat <bundle-id> [--variant <name|n>] --workspace <workspace> [--json] [--dry-run] [--if-rev <revision>]
```

They record or remove a seat (see [Seats](build-mode-and-templates.md#seats-which-app-goes-in-which-zone)) with no window to snap: "Slack goes in zone 2 of variant Comms". They act on a variant of the workspace named (`--workspace`, required, a [workspace-scoped command](#workspace-scoped-commands)), shown on any display or hidden: the active variant, or the one `--variant` names with the selector of `koko variant` (ASCII digits only is a variant number from 1, anything else a name matched exactly but without case).

- `<bundle-id>` is taken as typed and matched exactly, case included, as `windows[].bundleId` prints it. koko does not check that an app has it: a typo gives a seat no window ever takes.
- `<n>` is the zone's number in that variant's layout for the current display configuration, as `variants[].zones[].number` prints it in [koko state](koko-state.md). It need not be the layout on screen.
- `seat` takes the app out of every other zone of that arrangement and puts it last in zone n's list, as a snap does. An app already last in that zone is `ok: true, changed: false`; one in that zone but not last moves to last, which is a change. Core event `seatApp(_:zone:variant:in:)`, the variant from 0 and the zone from 1.
- `unseat` takes the app out of every zone's list in that arrangement. An app with no seat there, or a variant with no arrangement in the current configuration, is `ok: true, changed: false`. Core event `unseatApp(_:variant:in:)`.
- Only that variant's arrangement for the current display configuration changes. Its other configurations and the other variants keep their seats.
- No window moves and nothing is focused, in any variant, and nothing is launched. Show all and build mode on any display do not refuse either command.

A usage error (exit 2) is decided before any connection: a missing or extra operand ("seat needs a bundle id and a zone number", "seat takes a bundle id and a zone number: …", "unseat needs a bundle id", "unseat takes one bundle id: …"), a bundle id that is empty or holds a whitespace character ("a bundle id cannot be empty or contain spaces"), a zone that is not a whole number of 1 or more ("seat needs a zone number of 1 or more: <n>"; there is no upper cap), `--variant` or `--workspace` with no value, a missing `--workspace` ("seat needs --workspace <workspace>", "unseat needs --workspace <workspace>"), a `--display` ("seat takes --workspace, not --display"), and an unknown flag.

The app checks, in this order:

1. The workspace, as `koko switch` resolves it: `no_such_workspace` or `ambiguous` with the choices.
2. No busy check: show all, build mode on any display, a drag and an open prompt do not refuse either command, because nothing moves.
3. The variant: an unknown selector is `no_such_variant` ("No variant <selector>"), with the choices `"1"`...`"k"` followed by the variant names, in variant order.
4. `seat` only, the zone: a number below 1 or past that variant's zones is `no_such_zone` with "No zone <n> in variant <variant name>" and the choices `"1"`...`"k"`, empty when that variant has no layout in the current configuration.

A blank bundle id, which only a raw socket request can carry, is `refused` with "seat needs a bundle id" or "unseat needs a bundle id".

On success the reply's `display` is the display that shows the workspace, `null` when it is hidden, `focusOnly` is false and `workspace` is null. `acted` names the workspace and the variant seated in (the active one without `--variant`). `changed` follows the revision: each variant's seats for the current configuration are in it. `settings.json`'s copy of a numbered workspace's variants follows the change, as after a panel action; an unnumbered workspace's seats live in `state.json` alone. A `--dry-run` writes neither file and keeps the revision. Because a variant's zones are in the revision too, `--if-rev` also guards the zone number the agent read.

When `seat` names an app that has a tracked window in the workspace (left alone or not), `messages` holds one line, also for a dry run; the HUD does not show it:

- for the active variant, "A window of <bundle-id> is open and stays where it is; use koko zone --window to move it.";
- for another variant, "A window of <bundle-id> is open and stays where it is; applying variant <variant name> puts it in this seat only when that variant has no place for it yet." (`koko zone --window --seat` would snap it in the active variant's layout and seat it there).

`unseat` adds no line.

The seat takes effect the next time it is used: a variant change into that variant (`koko variant`, ⌃⌥⌘L, the panel) puts each window the variant does not remember into its app's seat; `koko variant --gather` and the panel's Gather then take, for each seated app with no window in the workspace, one parked window of it from a hidden workspace; while the variant is active, a new window of the app that opens in or joins the workspace takes its seat; and a new window that opens on another display can go to its seat when this workspace is shown and has no window of the app yet, as for a recorded seat. A seat never switches a display, and an app rule wins over a seat.

What they do not do:

- A seat in a variant does not move a window that variant already remembers: on a variant change, a remembered place comes before a seat.
- A later send, crossing or drop outside build mode of a window of that app never moves or drops the seat; only `koko unseat`, a ⇧-drop or free drop of the app's window on the build display in build mode, or `settings.json` removes it.
- koko does not check the bundle id, and launches nothing: tell the owner to open the app when its window is needed now.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Seats.swift` (`seat(_:inZone:ofVariant:in:)`, `unseat(_:ofVariant:in:)`, `variantZones`), `Sources/KokoCore/Workspace/Arrangement.swift` (`seat`), `Sources/KokoCore/Command/CommandParser.swift` (`parseSeat`, `parseUnseat`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveSeat`, `resolveUnseat`, `seatTarget`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift`, `SeatsTests."seating an app in an inactive variant changes only that variant's arrangement and moves no window"`, `SeatsTests."seating an app moves it out of its other zone and puts it last in the zone"`, `SeatsTests."the seat event on the active variant gives the same seats as koko zone --seat"`, `SeatsTests."unseating an app removes its seat in that variant only"`, `SeatsTests."a seat event that names nothing changes nothing"`, `SeatsTests."a seat event during show all or in build mode on either display records the seat and moves no window"`, `SeatsTests."on fixture A a seat event for the AW2724HF's workspace seats it and leaves the MacBook's alone"`, `SeatsTests."an app seated by the seat event while closed opens its next window in that seat"`, `GatherTests."a seat event on an inactive variant, then applying it and gathering, takes the app's parked window from a hidden workspace"`, `CommandParserTests."seat and unseat take their arguments, --variant, --workspace and the mutation flags"`, `CommandParserTests."seat and unseat with a missing, extra or malformed argument are usage errors"`, `CommandRequestTests."seat and unseat encode as one sorted line"`, `CommandResolverTests."seat resolves the workspace, the variant and the zone number to seatApp"`, `CommandResolverTests."seat checks the zone against the named variant's layout, not the active one"`, `CommandResolverTests."seat and unseat refuse an unknown variant and a workspace that does not exist, and reach a hidden workspace"`, `CommandResolverTests."seat and unseat refuse a blank bundle id that only a raw request can carry"`, `CommandResolverTests."seat with an open window of the app adds the line for its variant, and unseat adds none"`, `CommandResolverTests."seat and unseat resolve during show all and in build mode on either display"`, `CommandResolverTests."unseat resolves to unseatApp with the variant and needs no zone"`, `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"`, `EngineRequestTests."koko seat on an inactive variant writes its seat to the settings and moves no window"`, `RandomSequenceTests` (`seatChanges`, `unseatChanges`), `EngineRandomSequenceTests` (`koko seat`, `koko unseat`). Multiple displays: core-tested on fixture A (the AW2724HF case above), Engine-tested on one display, and hand-checked on arrangement A in the release gate (item 8), not recorded yet; arrangement B, the lid closed and three displays are not tested.

### koko rules

Rule changes from Settings, CLI and workspace number changes reach the core in time to route the next observed newcomer using the current settings.

`core` · `tested`

```
koko rules
```

`koko rules` sends `{"command":"rules","protocol":1}` and prints the Engine's live app rules and the active profile's preferred displays as one JSON object, pretty-printed with sorted keys and a trailing newline. For one rule and one preferred display it prints exactly:

```json
{
  "appRules" : [
    {
      "app" : "com.tinyspeck.slackmacgap",
      "workspace" : 3
    }
  ],
  "displays" : [
    {
      "display" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
      "slot" : "built-in",
      "uuid" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13"
    },
    {
      "display" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0",
      "slot" : "unclassified",
      "uuid" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"
    }
  ],
  "preferredDisplays" : [
    {
      "slot" : "externo 01",
      "workspace" : 4
    }
  ]
}
```

`displays` lists every connected display in `koko state`'s order, each `{"display","slot","uuid"}`: its key, its [slot](displays.md#slots-a-display-named-by-the-active-profiles-rules) by the active profile's rules or `"unclassified"`, and its CoreGraphics UUID, so the owner can copy a UUID into `koko display-rule add --uuid`; an empty array before the first launch. `appRules` is in settings order (`UserSettings.appRules`, where a new rule from `rule-set` or the Apps page goes last, and where `arrangement save` updates a ruled app's rule in place and appends the new ones), each `{"app","workspace"}` with the app's bundle id, and `"switch" : true` (sorted between them) only for a rule made with `--switch`. `preferredDisplays` is the active profile's, sorted by workspace number, each `{"slot","workspace"}` with the slot, listed whether or not a display with that slot is connected; none with no active profile. `workspace` is a number, also when no workspace has that number today (a hand-edited `settings.json` can name one). With no rule and no preferred display, each list prints as the encoder gives it: `[`, an empty line, then `]` indented.

The app answers it as a read between two steps of its Engine's loop, from its settings in memory, so it lists a rule a request has just set; it never reads `settings.json`. It needs neither trust nor the first launch. The reply on the wire is `{"app":…,"ok":true,"protocol":1,"rules":{…}}`, and the client prints only the `rules` object; a success prints nothing on standard error. When koko is not running it exits 69, as `ping` does, and once koko is quitting the reply is `shutting_down` (exit 4). `rules` always prints JSON and takes no flag: `koko rules --json`, `--dry-run`, `--if-rev` or an operand is a usage error ("rules takes no arguments: …").

Evidence: `Sources/KokoCore/Command/CommandReply.swift` (`RulesListing`, `PreferredDisplay`), `Sources/KokoCore/ReadModel/KokoCommand.swift` (`answer`, `pretty`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (the `rules` branch), `CommandReplyTests."a rules reply encodes as one sorted line"`, `CommandReplyTests."the rules listing keeps rule order and sorts preferred displays by number"`, `CommandRequestTests."rules, rule-set, rule-remove and prefer encode as one sorted line"`, `KokoCommandTests."rules prints the live app rules and preferred displays"` (a switch rule too), `EngineRequestTests."rule-set --switch writes a switch rule that koko rules lists, and rule-set without it clears it"`, `EngineRequestTests."koko rules reads the live settings before launch and while untrusted, and after finish gives no value"`

### koko rule-set, koko rule-remove and koko prefer

`core` · `tested` · `multi-display`

```
koko rule-set <bundle-id> <workspace> [--switch] [--json] [--dry-run] [--if-rev <revision>]
koko rule-remove <bundle-id> [--json] [--dry-run] [--if-rev <revision>]
koko prefer <workspace> <slot> [--json] [--dry-run] [--if-rev <revision>]
koko prefer <workspace> --clear [--json] [--dry-run] [--if-rev <revision>]
```

They change an [app rule](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace) ("a new window of Slack joins workspace 3"), as the Settings window's Apps page does (and as every [`koko arrangement save`](#koko-arrangement) does, for every app the desk gives a rule), and a workspace's [preferred display](displays.md#a-hidden-workspace-may-prefer-a-display) in the active profile ("workspace 4 prefers `externo 01`"), which the Displays page's pickers set too.

- `<bundle-id>` is taken as typed and matched exactly, case included, as koko compares bundle ids. An open app's id is `windows[].bundleId` in `koko state`. An empty id, or one with a whitespace character, is a usage error ("a bundle id cannot be empty or contain spaces"); nothing else is checked, since koko cannot tell whether an app with that id is installed.
- `<workspace>` is a [workspace selector](#workspace-and-display-selectors) and must resolve to a numbered workspace, because rules and preferred displays are kept by number (ADR-0011). Unknown is `no_such_workspace`, a shared name `ambiguous`, and a workspace with no number `refused` with "workspace <name> has no number" and no choices. The rule and the preference follow the workspace, not the number: [`koko renumber`](#koko-renumber) and the reorder move them with it, and [`koko delete`](#koko-delete) removes them.
- `<slot>` is a slot of the active profile: `built-in`, a slot of one of its rules, or the slot of a connected display (`externo 01#1` for the second of two monitors one rule matches), matched without case and stored as spelled there; quote a slot with a space, since `prefer 4 externo 01` is three operands, a usage error. Any other is a `usage` failure (exit 2), "trabalho has no slot externo 09", whose `choices` are the known slots in that order. With no active profile `prefer` is `refused`, "no active profile; koko profile use <name> chooses one", `--clear` too. The preference is kept in the active profile; another profile keeps its own.

What each does:

- `rule-set` adds the rule last for an app with none, or changes the app's rule in place, keeping its position, as the Apps page's picker does (`AppRule.rules`, which `Engine.setAppRule` also calls). It sets the whole rule: with `--switch` the rule switches to its workspace (`"switch": true` in `settings.json` and on the wire, `{"bundleId":…,"command":"rule-set",…,"switch":true,…}`, the key left out otherwise), and without it a switch rule stops switching. The rule the app already has, workspace and switch alike, replies `changed: false` and writes nothing. What a switch changes is in [A ruled app's new window opens in its workspace](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace): without it a new window switches no display and takes no keyboard, and the HUD says where it went.
- `rule-remove` removes the app's rule. An app with no rule replies `changed: false` and writes nothing. It resolves nothing from the desk.
- `prefer <workspace> <slot>` sets that workspace number's preferred slot in the active profile; the same slot again replies `changed: false`. `prefer <workspace> --clear` removes it; a number with none replies `changed: false`. `prefer` with neither a slot nor `--clear`, or with both, is a usage error.

The resolver checks, in this order: no busy state (show all, build mode, the name prompt and the Engine's prompts refuse none of them); for `prefer` an active profile; for `rule-set` and `prefer` the workspace, then that it has a number; for `prefer` with a slot, the slot. It computes from the Engine's settings, not from the core's copy (`state.appRules`, `state.displayProfiles`): `rule-set` and `rule-remove` return `appRulesChanged` with the new rules, `prefer` returns `displayProfilesChanged` with the profiles and the active profile's preference changed, or no event when nothing changes. On a real run the Engine takes the new value into its settings and writes the field that changed (`appRules` or `profiles`) in the same loop turn, before the event is handled, so the core holds it when the reply returns; the reply does not wait for `settings.json` to land, and `quit()` waits for it. A Settings window that is open shows the change at once. A dry run writes nothing and changes neither the settings nor the state. `state.json` is written with the same bytes, as for a Settings window change.

The reply is `changed: true` when the stored value changed, or with `--dry-run` when it would: a settings write counts as a change. For `rule-set` and `rule-remove` the revision does not move, because the read model holds no app rules, so the reply's `revision` is the one `--if-rev` was given unless something else changed the desk. `prefer` moves it, since each workspace's `preferredDisplay` is in the read model. `display` and `workspace` are null, `focusOnly` is false, `messages` is `[]` and `acted` is `{}`. A successful `koko rule-set com.tinyspeck.slackmacgap 3 --json` prints `{"acted":{},"app":"0.4.0 (57)","changed":true,"display":null,"dryRun":false,"ended":[],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}`; a `rule-set` to an unnumbered workspace prints `{"app":"0.4.0 (57)","error":{"choices":[],"code":"refused","message":"workspace Scratch has no number"},"ok":false,"protocol":1,"revision":"68444:13"}` and exits 4.

Trust, the first launch and `--if-rev` are checked as for every mutation. `--if-rev` guards what the command resolved from the desk (that the workspace still has its number) and the preferred displays, which are in the revision, but not the app rules: two writers of the same rule are last-writer-wins, as in the Settings window. `rule-remove` resolves nothing from the desk, and `--if-rev` is still checked.

A rule moves no open window and focuses nothing: it applies only to the app's new windows (see [app rule](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace)), and a preferred display is read only when a monitor arrives with no saved arrangement for the combination, when a `--switch` rule's new window opens for a hidden workspace and when a workspace move picks what the display a workspace left shows (ADR-0014); a rule without `--switch` never reads it. To move open windows, an agent reads `koko rules` and runs `koko send --window` for each window whose `bundleId` matches.

Evidence: `Sources/KokoCore/Settings/AppRule.swift` (`rules`), `Sources/KokoCore/Command/CommandParser.swift` (`parseRuleSet`, `parseRuleRemove`, `parsePrefer`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveRuleSet`, `resolveRuleRemove`, `resolvePrefer`), `Sources/KokoPlatform/Engine/Engine+Settings.swift` (`ruleReply`, `profileReply`, `takeRuleSettings`), `CommandParserTests."rule-set, rule-remove and prefer take their arguments and the mutation flags"` (`--switch` too), `CommandParserTests."a missing or extra argument, a blank or spaced bundle id, prefer with both or neither of a slot and --clear, --display, and any flag or argument on rules are usage errors"`, `CommandResolverTests."rule-set resolves a numbered workspace to the new rules and stores its number"`, `CommandResolverTests."rule-set with the rule it already has gives no events and wroteSettings false"`, `CommandResolverTests."rule-set --switch sets the rule's switch, and rule-set without it clears it"`, `CommandResolverTests."rule-set and prefer refuse an unnumbered workspace, an unknown one and a shared name"`, `CommandResolverTests."rule-remove drops the app's rule, and an app with no rule gives no events"`, `CommandResolverTests."prefer stores a slot of the active profile as spelled there and refuses one it does not have"`, `CommandResolverTests."prefer offers the slot of each connected display, two monitors of one rule apart by position"`, `CommandResolverTests."prefer with no active profile is refused"`, `CommandResolverTests."prefer --clear removes the preference, and a number with none or the same slot again gives no events"`, `CommandResolverTests."the rule commands resolve during show all, in build mode and with the name prompt open"`, `CommandResolverTests."the rule commands compute from the settings in the context, not from the state's copy"`, `EngineRequestTests."rule-set writes the app rules once and the core has them when the reply returns"`, `EngineRequestTests."rule-set --switch writes a switch rule that koko rules lists, and rule-set without it clears it"`, `EngineRequestTests."a dry-run rule-set or prefer replies changed true and writes and changes nothing"`, `EngineRequestTests."prefer --clear and rule-remove write their own field once, and a no-op writes nothing"`, `EngineRequestTests."prefer stores the slot in the active profile, and the core has it when the reply returns"`, `EngineProfilesTests."koko prefer by slot and --clear round-trip through the active profile in settings.json"`, `EngineProfilesTests."koko prefer with a slot the active profile does not have is a usage error that changes nothing"`, `EngineRequestTests."prefer moves the revision; a move with the if-revision from before the prefer is refused"`, `EngineRequestTests."rule-set and rule-remove keep the revision, with a preferred display set"`, `EngineRequestTests."a rule set from the CLI sends the app's next new window to its workspace"`, `EngineRequestTests."rule-set with a stale if-revision is refused and writes nothing"`, `EngineSettingsTests` (the Settings window's setters, unchanged), `EngineRandomSequenceTests` (`koko rule-set`, `koko rule-remove`, `koko prefer`, and the core's rules and profiles equal to the settings' after each step)

### koko profile and koko display-rule

`core` · `tested` · `multi-display`

```
koko profile list
koko profile add|remove|use <name> [--json] [--dry-run] [--if-rev <revision>]
koko display-rule list <profile>
koko display-rule add <profile> <slot> --name <text>|--uuid <uuid> [--json] [--dry-run] [--if-rev <revision>]
koko display-rule remove <profile> <slot> [--json] [--dry-run] [--if-rev <revision>]
koko display-rule add-uuid <profile> <slot> <uuid> [--json] [--dry-run] [--if-rev <revision>]
```

They edit the display profiles of `settings.json` (`profiles`, each `{"name","rules"}` with its rules in creation order, each `{"slot","nameContains","uuids"}`, and `activeProfile`), whose active profile gives each display its [slot](displays.md#slots-a-display-named-by-the-active-profiles-rules).

- `profile list` prints `{"active","profiles"}` pretty-printed with sorted keys, `active` the active profile's name or `null`; `display-rule list <profile>` prints the same object with that profile alone. Both are reads, as `koko rules` is, and take no flag.
- `profile add` adds a profile with no rules, last; it is not made active, and a name another profile has, ignoring case, is `refused`. `profile use` makes it the active profile until the next display change, which [chooses the profile](displays.md#the-connected-displays-choose-the-active-profile) by the rules again. `profile remove` removes it with its saved arrangements, so a profile of that name added later has none; removing the active profile leaves none active.
- `display-rule add` adds a rule for `<slot>` last in the profile: `--name <text>` matches a display whose name contains the text, ignoring case, `--uuid <uuid>` one whose UUID it is. Exactly one of the two; a slot the profile has a rule for already is `refused` ("use koko display-rule add-uuid, or remove it first"). `add-uuid` adds a UUID to the slot's rule (a rule may then match by name or by UUID); a UUID it lists already changes nothing. `remove` removes the slot's rule.
- A UUID must read as one and is stored in capitals, as CoreGraphics gives it (`koko state`'s `displays[].uuid`). A slot name that is blank, holds a `#`, or is `built-in` or `unclassified` is a usage error. Profile and slot names are trimmed and matched without case.
- An unknown profile, or a slot the profile has no rule for, is the reply's `usage` code (exit 2), with the profiles' names, or the profile's slots, as `choices`. The other usage errors are decided before any connection.
- The app checks a rule again, since a socket request skips the parser: a `display-rule-add` with neither non-blank `nameContains` nor a `uuid`, and a `uuid` on `display-rule-add` or `display-rule-add-uuid` that does not read as a UUID, are `refused`.

The Engine changes its settings and writes the fields that changed (`profiles`, `activeProfile`) before the core handles `displayProfilesChanged`, as `rule-set` does, so the core has re-classified the displays when the reply returns; no window moves. The reply is `changed: true` when the settings changed, or with `--dry-run` when they would; the revision does not move, since the slot is not in the revision key. A dry run writes nothing.

Evidence: `Sources/KokoCore/Command/ProfileChange.swift`, `Sources/KokoCore/Command/CommandParser.swift` (`parseProfile`, `parseDisplayRule`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveProfileChange`), `Sources/KokoPlatform/Engine/Engine+Settings.swift` (`profileReply`), `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`profiles`, `displayRules`), `CommandParserTests."profile and display-rule take their arguments and the mutation flags"`, `CommandParserTests."a missing subcommand, name, rule or UUID, a reserved slot name and a stray flag are usage errors"`, `CommandRequestTests."profile and display-rule requests encode as one sorted line"`, `ProfileChangeTests`, `SettingsCodecTests."profiles are written with their rules in order, and the active profile by name"`, `EngineProfilesTests."profile and display-rule commands round-trip through settings.json and give the DELL its slot"`, `EngineProfilesTests."an unknown profile or slot is a usage error that changes nothing"`

### koko arrangement

`core` · `tested` · `multi-display`

```
koko arrangement list
koko arrangement show [<combination>]
koko arrangement save [--json] [--dry-run] [--if-rev <revision>]
koko arrangement apply [<combination>] [--json] [--dry-run] [--if-rev <revision>]
koko arrangement remove [<combination>] [--json] [--dry-run] [--if-rev <revision>]
```

They act on the [saved arrangements](displays.md#a-saved-arrangement-per-profile-and-monitor-combination) of the active profile. A combination is the slots of the connected displays, sorted and joined by commas, an unclassified display by its key (`koko state`'s `arrangement.combination`), such as `built-in,externo 01`; quote it when a slot has a space. `show`, `apply` and `remove` without one take the connected combination.

- `save` saves the workspace each slot shows and every workspace's layout for the connected combination, replacing what was saved there, stamped with the time of the save (the Engine's wall clock, to the second). It also merges the rules the desk gives into the [app rules](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace) (`WorkspaceState.appRulesFromDesk`): the desk gives one per app with a bundle id whose windows, left-alone and parked ones included, are all in one numbered workspace, naming it. A ruled app's rule is updated in place and keeps its `switch`; a new one is appended with none, the new ones sorted by workspace number, then bundle id. Every other rule is kept as it is, a hand-made one included: the rule of an app with no window, or with windows in two workspaces or in an unnumbered one (settings-ux-redesign Issue 02, which amends `.scratch/arrangement-app-rules/spec.md`, where a save replaced the rules). The rules are computed from the Engine's settings and written as `rule-set` writes them. `messages` is `["Saved the arrangement of <combination> in profile <profile>", "App rules: <n> from the desk"]`: n is the number of rules the desk gives, with no plural form, as in `App rules: 1 from the desk` or `App rules: 0 from the desk`. Only these explicit saves (the CLI, the status menu and the Settings window) write the rules; the save on quit does not. A desk with no window is the reply's `usage` code (exit 2), "the desk is empty: there is no window to save".
- `apply` does what plugging that combination in does: each display shows its slot's saved workspace, then the saved layouts, and every display is re-asserted; a saved workspace deleted since is skipped and its HUD line is in `messages`. Only the connected combination applies: another, saved, is `refused` ("… is not the connected combination (…); an arrangement applies only to its own"), since nothing is copied from another combination.
- `remove` forgets one saved arrangement of the active profile, connected or not.
- `list` prints `{"active","arrangements","combination"}` pretty-printed with sorted keys: `active` the active profile's name or `null`, `combination` the connected one, and `arrangements` every saved one, by profile then combination, each `{"combination","profile","savedAt","shown","workspaces"}`, `savedAt` the UTC time of the save to the second as `koko log` prints it (`2026-11-28T23:20:05Z`), `null` for a save from before koko kept it, `shown` the id of the workspace each slot showed and `workspaces` the ids of the workspaces whose layouts it holds. It is a read and takes no flag.
- `show` prints one saved arrangement of the active profile, `{"combination","profile","savedAt","shown","workspaces"}`, pretty-printed with sorted keys; `savedAt` as in `list`. `shown` gives, by slot, the workspace that slot shows as `{"id","number","name"}`, by its number and name now, or `null` for one deleted since. `workspaces` has one entry per saved workspace, in the saved order, `{"id","number","name","variant","variantName","zones","windows"}`: its number and name now (`number` `null` and the saved name for one deleted since), and the variant active at the save by its number from 1 and its name. `zones` are that variant's saved zones in layout order with the keys of a `koko state` variant zone (`number`, `x`, `y`, `width`, `height`, `accordion`, `apps`); `windows` its saved placements, by member id, each `{"app","bundleId","title","key","placement","zoneNumber","frame","slot"}`: the member as it is now (`app`, `bundleId`, `title` and `key` all `null` for a member gone since, `key` and `title` `null` while it has no tracked window), `placement` `"zone"` or `"free"`, `zoneNumber` for a zone placement and `frame` (`{x, y, width, height}` in points) for a free one, else `null`, and `slot` the slot of the display the placement names. It is a read, changes nothing, and takes no flag.
- With no active profile, `show`, `save`, `apply` and `remove` are `refused` ("no active profile; koko profile use <name> chooses one"). A combination the active profile has not saved is `usage` (exit 2), with the saved combinations as `choices`. The other usage errors (a missing or unknown subcommand, a combination on `save` or `list`, more than one combination, an unknown flag, any flag on `show`) are decided before any connection.

The reply's `display` is null, `focusOnly` false, `workspace` null and `acted` `{}`. The saved arrangements and the app rules are not in the revision key, so `save` and `remove` reply `changed: true` when what was saved changed, or for `save` when the app rules changed, or with `--dry-run` when either would, without moving the revision; `apply` moves it when a window or a workspace moved. A dry run saves, removes, moves and writes nothing, and prints the same `messages`. For `save`, `--if-rev` guards the desk the rules are computed from, not `settings.json`: two writers of the rules are last-writer-wins. A failed `settings.json` write is only logged, and the reply still reports the rules.

Evidence: `Sources/KokoCore/Command/ArrangementAction.swift`, `Sources/KokoCore/Command/CommandParser.swift` (`parseArrangement`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveArrangement`, `resolveArrangementShow`), `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift` (`appRulesFromDesk`), `Sources/KokoPlatform/Engine/Engine+Settings.swift` (`arrangementReply`), `Sources/KokoCore/Command/CommandReply.swift` (`ArrangementsListing`), `Sources/KokoCore/Command/SavedArrangementDetail.swift`, `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`arrangement`, `arrangements`, `arrangementShow`), `Sources/KokoPlatform/Engine/Engine+Command.swift` (`changed`), `CommandParserTests."arrangement takes its subcommand, a combination for show, apply and remove, and the mutation flags"`, `CommandParserTests."a missing subcommand, an extra combination and a stray flag are arrangement usage errors"`, `CommandRequestTests."arrangement requests encode as one sorted line"`, `EngineArrangementTests."koko arrangement save, list, apply and remove round-trip through the CLI"`, `EngineArrangementTests."koko arrangement save on an empty desk is refused as a usage error"`, `EngineArrangementTests."a dry-run save replies changed true and saves nothing"`, `EngineArrangementTests."each save merges the desk's app rules into settings.json and a ruled app's new window follows its rule"`, `EngineArrangementTests."a dry-run or refused save leaves the app rules and settings.json untouched"`, `EngineArrangementTests."a save that changes only the app rules replies changed and restores them, and one more changes nothing"`, `AppRulesFromDeskTests`, `CommandResolverTests."koko arrangement save also writes the desk's app rules and counts them"`, `CommandResolverTests."koko arrangement save updates a moved app's rule in place and keeps the rules of apps not on the desk"`, `CommandResolverTests."koko arrangement save of a desk that gives no rule keeps every rule"`, `EngineArrangementTests."koko arrangement show prints what the connected combination saved, and refuses one not saved"`, `EngineArrangementTests."the menu's Save Arrangement over a saved one stamps the Engine's wall clock into state.json"`, `CommandResolverTests."koko arrangement show gives each slot's workspace and each saved window's zone number and slot"`, `CommandResolverTests."koko arrangement show names workspaces and members as they are now"`, `CommandResolverTests."koko arrangement show is refused with no active profile and fails on a combination not saved"`, `KokoCommandTests."arrangement list prints each entry's save time to the second, null for a save without one"`, `KokoCommandTests."arrangement show prints the saved arrangement it is answered, every missing value as null"`, `KokoCommandTests."an arrangement show usage error is decided before any connection"`. The Settings window's Profiles page takes the same path (`Engine.changeArrangement`, see [Settings… opens the Settings window](menu-bar-and-login.md#settings-opens-the-settings-window)).

### Names of digits only

`core` · `tested`

A workspace or variant name of ASCII digits only, once whitespace and newlines are trimmed as the core trims it (`3`, ` 12 `, `007`), is a usage error (exit 2) on the four commands that set a name: `rename`, `new --name`, `variant-add` and `variant-rename`, "koko: a workspace name cannot be only digits: <name>" or "koko: a variant name cannot be only digits: <name>", with the trimmed name. It is decided before any connection, also with `--dry-run`. A name with a digit and anything else (`3a`, `Room 3`) is a name like any other. The reason is the selectors: a one-digit workspace name is shadowed by the workspace number (`koko switch 3` reaches number 3, never the one named "3", and `delete` takes the number), and any digit-only variant name by the variant number (`variant-delete 2`). All digits are refused for both kinds, so the rule is one (explicit-cli Issue 05, spec default 6).

Template names are not checked: a template is selected by name only (`koko template` matches the name without case; nothing takes a template number), so `koko save 3` saves a template named "3" that `koko template 3` reaches.

Out of scope: a name set in the Settings window, the build-mode panel (the name prompt, Rename…, New variant…) or by editing `settings.json` is not checked, and the app does not check the name either, so a raw socket request with a digit-only name is applied. So a digit-only workspace or variant name can still exist. `id:<n>` stays the way to reach such a workspace, and the variant number such a variant.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`digitsOnlyProblem`, `parseRename`, `parseNew`, `parseVariantAdd`, `parseVariantRename`), `CommandParserTests."a workspace or variant name of digits only is a usage error, also with --dry-run, and any other is sent"`, `KokoCommandHelpTests`

### Workspace and display selectors

`core` · `tested` · `multi-display`

A workspace is:

- `1`...`9`, a workspace number (exactly one digit);
- `id:<n>`, a workspace id as `koko state` prints it, the only way to reach a workspace whose name is one digit from 1 to 9, and with its name the way to reach an unnumbered one. The CLI does not set an all-digit name, but one set elsewhere can exist (see [Names of digits only](#names-of-digits-only));
- anything else, a name, matched exactly but without case. A name two workspaces share is `ambiguous`, with their `id:` selectors as choices.

An unknown workspace is `no_such_workspace`, with the selectors that exist as choices: each workspace's number, or `id:<n>` when it has none, the numbered ones first by number, then the others by id.

A display is:

- `focused`: the display a hotkey acts on (`focusedDisplay ?? main`, ADR-0010), resolved when the request runs. It is never a default: every display-scoped command requires `--display` (explicit-cli Issue 01), so `focused` is always typed. With no main display known it is `no_such_display`;
- `main`, the main display;
- `1`...`n`, counting the displays in reading order (main first, then by x, then by y), the order of `koko state`'s `displays`. The count shifts when the main display changes, for example when the lid closes;
- `<uuid>#<index>`, a display key as `koko state` prints it. Quote it in a shell: zsh keeps a `#` inside a word, but a `#` at the start of a word begins a comment, so write `koko switch 2 --display '37D8832A-2D66-02CA-B9F7-8F30A301B230#0'`.

A number, as a workspace id or a display ordinal, is plain ASCII digits: `+1`, `01` and `id:03` are not numbers, so they match nothing.

A display that is not connected, an ordinal out of range, or a malformed key is `no_such_display`, with the connected keys in reading order as choices. The CLI never sends the core a display that is not connected; the core would change nothing for it (explicit-cli Issue 04).

Evidence: `Sources/KokoCore/Command/CommandResolver.swift` (`display(_:in:)`, `workspace(_:in:)`), `CommandResolverTests."main, a reading-order ordinal and a key each name their display"`, `CommandResolverTests."an unknown number gives no such workspace with the selectors that exist"`, `CommandResolverTests."a display that is not connected gives no such display with the connected keys"`, `CommandResolverTests."a name is matched without case and a shared name is ambiguous"`, `CommandResolverTests."with no main display known, the focused display is no such display"`

### Workspace-scoped commands

`core` · `tested` · `multi-display`

`template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat` and `unseat` act on a workspace, so they name it: `--workspace <workspace>` is required, any [workspace selector](#workspace-and-display-selectors), resolved as `koko switch` resolves it (`no_such_workspace`, `ambiguous` with the choices). The workspace may be shown on any display or hidden (explicit-cli Issue 07, spec default 3 as the owner decided it on 2026-11-25). Without `--workspace` the command is a usage error (exit 2), "koko: <command> needs --workspace <workspace>", decided before any connection and also with `--dry-run`; a `--display` before any `--` is a usage error too, "koko: <command> takes --workspace, not --display". `--help` needs neither.

- A workspace a display shows changes on that display, whichever it is, with the restores the command gives today; the focused display and the other displays stay as they are.
- A hidden workspace changes its arrangement for the current display configuration (zones are fractions, so no display is needed) and no window moves: its windows take the new zones or places the next time it is shown. A command that must move a window into it is refused: `variant --gather` of a hidden workspace is `refused`.
- Show all refuses only what would move windows: `template`, `variant` and a `variant-delete` of the active variant of a workspace a display shows, with "show all is on; run koko show-all --off first". The same on a hidden workspace goes ahead.
- The reply's `display` is the key of the display that shows the workspace, null when it is hidden; `acted.workspace` is the workspace named.

The core events name the workspace (`WorkspaceID`): `applyTemplate(_:to:)`, `applyVariant(_:to:)`, `createVariant(named:in:)`, `nameVariant(_:to:in:)`, `removeVariant(_:in:)`, `seatApp(_:zone:variant:in:)`, `unseatApp(_:variant:in:)`. The build-mode panel's own events (`chooseTemplate`, `chooseVariant`, `addVariant`, `renameVariant`, `deleteVariant`) still name the build display.

Multiple displays: core-tested on fixture A for each event with the workspace shown on the focused display, on the other display and hidden (`WorkspaceScopedEventsTests`), resolver-tested on fixture A and Engine-tested on arrangement A; not checked by hand on two monitors.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`displayGiven`), `Sources/KokoCore/Command/CommandResolver.swift` (`workspaceTarget`), `CommandParserTests."a workspace-scoped command without --workspace, or with --display, is a usage error, also with --dry-run"`, `CommandRequestTests."a workspace-scoped request without a workspace does not decode"`, `WorkspaceScopedEventsTests`, `EngineRequestTests."koko template and save reply the workspace named and the display that shows it, none when hidden, dry run included"`

### The reply of a command that changes the desk

`core` · `tested`

Without `--json`, a success prints nothing and an error prints `koko: <message>` on standard error. With `--json`, standard output gets the reply as one line of JSON, for successes and errors alike:

```json
{"acted":{"workspace":{"id":2,"name":"Mail","number":2}},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"ended":[],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}
```

```json
{"app":"0.4.0 (57)","error":{"choices":["1","2","3","id:9"],"code":"no_such_workspace","message":"No workspace 7"},"ok":false,"protocol":1,"revision":"68444:12"}
```

- `changed` is whether the revision moved, the command wrote the settings (`save`, `rule-set`, `rule-remove`, `prefer`, `arrangement save`) or `ended` is not empty, or with `--dry-run` whether it would. The focused display is not in the revision, so `focus` and `focus-display` answer `changed: false, focusOnly: true`. Ending build mode or a prompt alone is `changed: true` too, though neither is in the read model, so the revision may stay.
- `ended` lists the modes and prompts the command ended, or with `--dry-run` would end, in this order: `"showAll"`, `"buildMode"`, `"namePrompt"` (⌃⌥⌘N's), `"templatePrompt"` (Save as template… or a template's Rename…) and `"variantPrompt"` (New variant… or a variant's Rename…); `[]` when none. The Engine reads it from the state before and after the events (for a dry run, the copy they were handled on) and the prompts open before them: show all ends with `show-all --off`, build mode and its prompts with a switch on the build display (or a move, swap or delete that changes what it shows), the name prompt with them, and a variant's Rename… also when the variant names of the build display's workspace change, as when `variant-add` adds one. A switch on the build display with ⌃⌥⌘N's prompt open replies `"ended":["buildMode","namePrompt"]`; `show-all --off` replies `"ended":["showAll"]`.
- `revision` is the revision once the command was handled; an error reply from the app carries it too, and a `revision_conflict` also carries `conflict.changed` (see [--dry-run and --if-rev](#--dry-run-and---if-rev)).
- `display` is the key of the display the command acted on, `focusOnly` is true only when the command moved the focus and nothing else changed (`focus` and `focus-display`, whose `changed` is false) and false for every other command, `messages` holds the command layer's lines first (which the HUD never shows: `delete`'s destination line, and the zone ids line of `template` and `variant`, and of `variant-delete` when it deletes the active variant, and `seat`'s open-window line) and then the core's HUD texts, which the HUD still shows. For a workspace-scoped command (`template`, `variant`, `save`, the variant edits, `seat`, `unseat`), `display` is the display that shows the workspace, null when it is hidden. `display` is null for `rename`, `show-all`, `rule-set`, `rule-remove` and `prefer`, and for `send --window` when the window ends up parked (see [send and zone by window key](#send-and-zone-by-window-key)). `workspace` is `{"id","name","number"}` for `new` (see [koko new](#koko-new)) and null for every other command.
- `acted` names what the command acted on, from the desk the command was resolved against (a dry run too), each key present only when it applies, `{}` when none does, its keys sorted like the rest of the reply. `workspace` (`{"id","name","number"}`, `number` null for an unnumbered workspace) is the workspace named by `switch`, `move-workspace`, `swap`, `rename` and `delete` (with its name before a rename), the one `new` created, the one `--workspace` named for `template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat` and `unseat`, a `send`'s target and the window's own for `zone`. `window` (`{"app","key"}`, the window key and its app's bundle id) is the window `send`, `zone` and `focus` acted on, the one `--window front` resolved to included. `variant` (`{"name","number"}`, its 1-based number) is the variant `variant`, `variant-rename`, `variant-delete`, `seat` and `unseat` acted on, and the new one for `variant-add`. `show-all`, `focus-display`, `rule-set`, `rule-remove` and `prefer` reply `acted: {}`. A script reads `acted` to confirm the target: with `--display focused` or `--window front` it is the only record of which workspace or window that was.

An error the client decides with no reply from the app (`usage`, `not_running`, `not_responding`, `path_too_long`, `koko log`'s `no_event_log` and `cannot_read_event_log`, and `protocol_mismatch` when the reply's own `protocol` is not 1) still prints `koko: <message>` on standard error, and with `--json` among the arguments it prints `{"error":{"choices":[],"code":…,"message":…},"ok":false}` on standard output, with no `app`, `protocol` or `revision`. So an agent that parses standard output always gets one JSON object; this holds for `ping --json` and `state --json` too, which are usage errors. A reply whose error code the client does not know is handled as `protocol_mismatch`, since the app and the client ship in one bundle; it keeps the reply's `app`, `protocol` and `revision`, so with `--json` it prints as a reply, not in the client-decided shape.

Evidence: `Sources/KokoCore/Command/CommandReply.swift`, `Sources/KokoCore/ReadModel/KokoCommand.swift` (`answer`, `clientError`), `CommandReplyTests."a mutation reply encodes every key, null included, as one sorted line"`, `CommandReplyTests."acted names the workspace, window and variant with sorted keys, a missing number as null"`, `CommandReplyTests."ended lists the modes in the order the reply gives them, not sorted"`, `EngineRequestTests."a switch on the build display with the name prompt open says build mode and the prompt ended, dry run too"`, `EngineRequestTests."a switch on the build display with a template or variant prompt open says that prompt ended, dry run too"`, `EngineRequestTests."a variant added while a variant's rename prompt is open says that prompt ended, dry run too"`, `EngineRequestTests."koko show-all restores every parked window, a second show-all changes nothing, and --off ends it once"`, `KokoCommandHelpTests`, `CommandResolverTests."switch, move-workspace, swap, rename and delete name the workspace they were given"`, `CommandResolverTests."send, zone and focus name the window, send its target workspace and zone the window's own"`, `CommandResolverTests."a send to a workspace shown on another display leaves the moved line to the send rule"`, `EngineRequestTests."koko send to a workspace another display shows says the window moved there, dry run too"`, `CommandReplyTests."an Engine's error reply carries the revision"`, `CommandReplyTests."an error code the client does not know decodes as a protocol mismatch"`, `KokoCommandTests."success prints nothing, --json prints the reply, an error prints its message on stderr"`

### Error codes and exit codes

`core` · `tested`

The JSON code is the contract; the exit code groups codes for shells.

| Exit | Codes |
| --- | --- |
| 0 | ok, no-op included |
| 1 | `koko state` fell back to `state.json`, and the file is missing, unreadable or undecodable; `koko log` found no event log or could not read it |
| 2 | `usage`, decided before any connection: an unknown command or flag, a missing or extra argument, `--name`, `--display`, `--workspace`, `--variant` or `--if-rev` with no value, `--display` on `send`, `zone`, `rename`, `show-all`, `focus` or `focus-display` (whose display is its operand), `focus-display` without a display, a display-scoped command (`switch`, `move-workspace`, `swap`, `delete`, `new`) without `--display` (with `--dry-run` too), a workspace-scoped command (`template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat`, `unseat`) without `--workspace` (with `--dry-run` too) or with `--display`, `send` or `zone` without `--window` (with `--dry-run` too), `--window` on `focus`, `move-workspace` or `swap`, `--yes` on any command but `delete` and `variant-delete`, `--overwrite` on any command but `save`, a zone number that is not 1 or more, a `--window` value that is neither `front` nor a key of 1 or more, a blank name for `rename`, `new`, `save`, `variant-add` or `variant-rename`, a bundle id that is empty or holds a whitespace character, `prefer` with both or neither of a display and `--clear`, `--clear` on any command but `prefer`, a flag or operand on `templates` or `rules`, an operand, an unknown flag, a `--last` that is not 1 or more or a `--category` other than `events` or `socket` on `log`, `delete` or `variant-delete` without `--yes` (unless `--dry-run`), a `profile` or `display-rule` subcommand that is missing or unknown, a blank profile name, a `display-rule add` with both or neither of `--name` and `--uuid`, a UUID that does not read as one, a slot name that is blank, holds a `#` or is `built-in` or `unclassified`, an `arrangement` subcommand that is missing or unknown, a combination on `arrangement save` or `list`, a flag on `arrangement show`, more than one combination; and the app's own `usage` reply for an unknown profile or slot, a combination the active profile has not saved, and `arrangement save` on a desk with no window |
| 3 | `no_such_workspace`, `no_such_display`, `no_such_zone`, `no_such_template`, `no_such_variant`, `no_such_window`, `ambiguous` |
| 4 | `not_trusted`, `not_ready`, `refused`, `shutting_down` |
| 5 | `revision_conflict` |
| 69 | `not_running`, `not_responding`, `protocol_mismatch`, `path_too_long` |

Each reply code maps to its exit status in one switch with no default, so a new code does not compile until it has one. `not_running` and `not_responding` are not reply codes: no reply carries them.

Evidence: `Sources/KokoCore/Command/CommandErrorCode.swift`, `Sources/KokoCore/Command/CommandTransportResult.swift`, `KokoCommandTests."each error code maps to its exit code"`

### --dry-run and --if-rev

`core` · `tested`

Both go to the Engine's request path unchanged, so every later command that changes the desk gets them. The Engine checks, inside its loop and in this order: trust (`not_trusted`), the first launch (`not_ready`), then `--if-rev` (`revision_conflict` unless the desk the revision saw is the desk now), and only then resolves the selectors. So the check and the change are atomic. A dry run handles the switch's events on a copy of the state: it replies with what `changed` would be and the display it would use, and writes, moves and focuses nothing; the revision stays.

An accepted `--if-rev` means "the same desk", not "nothing happened in between". The counter still moves once per loop step that changes the revision key, so tokens stay readable and grow, and the Engine records the key of each of its last 32 counters. It accepts a token koko gave in this run whose recorded key equals the current key: a desk that changed and changed back (A → B → A: an app hidden and shown, a switch there and back, a dialog opened and closed, a minimize and restore) keeps an `--if-rev` that saw A. It refuses a token whose key differs, a token of another run (another pid), a malformed one, and one older than the 32 kept. The focus was never guarded anyway. The reply still carries the current `revision`.

A `revision_conflict` reply carries `conflict`, `{"changed":[…]}`, beside `error` and `revision`: what differs between the two keys, coarsely and with no title or name, so it is safe to log. `"displays"` (a display's frame, or the workspace it shows), `"showingAll"`, `"ready"`, `"workspaces"` (a workspace created, deleted or moved in the order), and for a workspace in both keys `"workspace:id:<id>"` (its number, name or preferred display) and that label with `.windows`, `.zones` or `.variants`. A workspace is named by its `id`, in the `id:<n>` selector form, since its number can be missing or change between the two keys. `changed` is `null` when koko cannot tell: another run's token, a malformed one, or one older than the 32 kept. For example, `{"app":"0.4.0 (57)","conflict":{"changed":["workspace:id:1.windows"]},"error":{"choices":[],"code":"revision_conflict","message":"the desk changed: its revision is now 68444:2"},"ok":false,"protocol":1,"revision":"68444:2"}`.

Evidence: `Sources/KokoPlatform/Engine/Engine.swift` (`answer`), `Sources/KokoPlatform/Engine/Engine+Revision.swift` (`revisionConflict(for:)`), `Sources/KokoCore/ReadModel/ReadModel.swift` (`changedParts(since:)`), `EngineRequestTests."a dry-run switch moves no window and keeps the revision"`, `EngineRequestTests."a switch with a stale --if-rev is refused with the current revision"`, `EngineRequestTests."a change undone before the request keeps an if-revision that saw the same desk"`, `EngineRequestTests."an if-revision whose desk differs is refused, naming the part that changed"`, `EngineRequestTests."an if-revision from another run, or older than the last 32 revisions, is refused naming nothing"`, `ReadModelTests."the revision key of a desk equals its key once a change is undone"`, `ReadModelTests."the changed parts of two keys name what differs, coarsely, and nothing for the same desk"`, `CommandReplyTests."a revision conflict says what changed, or null when koko cannot tell"`

### Busy states: a command does what its hotkey would

`core` · `tested`

The CLI adds no `busy` refusal for a drag in progress, an open prompt (the name prompt, or the Engine's rename, template, variant or hotkey-recording prompts) or a pending desk re-assert, and queues nothing. The switch's event goes to the reducer exactly as ⌃⌥⌘N's does: with the name prompt open, `koko switch` on the build display closes it, as the hotkey does, and so does `koko new` there, which keeps the prompted workspace, while a switch on another display leaves it open; whatever the reducer does with the hotkey's event during a drag, the CLI does, and `changed` says whether the desk moved.

The template and variant prompts do not block `koko template`, `koko variant`, `koko save`, `koko variant-add`, `koko variant-rename` or `koko variant-delete` either. The rule commands (`rule-set`, `rule-remove`, `prefer`) check no busy state at all, and their `appRulesChanged` changes no busy state. Neither do `seat` and `unseat`, which move nothing, nor `focus`, whose event goes to the reducer during a drag, with a prompt open or with a desk re-assert pending, as ⌃⌥⌘C's focus does; the reducer has no drag or prompt guard on a focus. `move-workspace` and `swap` check no busy state either: their move and swap go to the reducer as ⌃⌥⌘⇧→'s move does, ending build mode and the name prompt when they change the build display's workspace, and the Engine's template and variant prompts close with build mode. Show all is the one view the CLI does refuse, where a hotkey would end it; build mode refuses only `show-all`, and `new` on another display while the name prompt is open, as their hotkeys are refused (see [Show all refuses the commands that would move windows](#show-all-refuses-the-commands-that-would-move-windows)).

Evidence: `EngineRequestTests."a switch while the name prompt is open closes it, as the hotkey does"`, `NewWorkspaceTests."createWorkspace ends show all and an open name prompt"`, `RandomEngineRun` (`sendCommand`, which sends `koko switch`, `koko new`, `koko template`, `koko variant` and `koko save` at any step)

### Help and --version never connect

`core` · `tested` · `hand-checked`

`koko --help`, `-h` and `help` print a compact command index grouped by task, with common mutation options listed once. `koko <command> --help`, `koko <command> -h` and `koko help <command>` print that command's syntax, relevant selectors and restrictions, options and examples. `koko help protocol` describes JSON replies, revisions and exit codes; `koko help modes` describes show all and build mode restrictions. Unknown help topics and extra help operands exit 2.

Help, usage errors and `koko --version` never touch the socket or state file. Help goes to stdout with exit 0. Usage errors go to stderr with the affected command's help, or the overview for an unknown command; `--json` preserves the usage error on stdout. A `--help` name after `--` remains an operand for commands that accept names.

`koko --version` prints `koko <major>.<minor>.<commit-count>-<commit>` for an installed build, with the numeric build as fallback when no commit metadata exists, and `koko unknown` when no version metadata exists. Run through `~/.local/bin/koko`, the binary locates its app bundle from its executable's real path.

Evidence: `KokoCommandHelpTests`, `CommandParserTests`, `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"`, `AppVersionTests`.

### The socket

`core` · `tested`

The app listens on `~/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock`.

- The `socket/` folder is set to mode 0700 on every start, also when it already exists, and the socket file to 0600 after `bind`.
- The server closes any connection whose peer uid (`getpeereid`) is not its own.
- Each connection carries one JSON request line of at most 64 KiB (65,536 bytes before the newline) and gets one reply line, then closes. A longer line, or a line that is not request JSON, is closed without a reply. A client that sends nothing within 2 s is dropped, and the next client is answered.
- At start, an existing socket file is probed with `connect`: a refused connection means a stale file, which is removed and replaced; an accepted one means another server holds the path, so the app logs it and does not listen.
- A path longer than 103 bytes (the 104-byte `sun_path` less its NUL) is refused: the app logs it and does not listen, and the client never connects.
- The listener starts right after `engine.start()`, so only the copy that passed the single-instance check listens. It is not a trust-gated service. When termination begins, it stops and its file is removed, before the windows come back.
- Each request the app answers, and each connection it drops without a reply while it listens, writes one `socket` log line: the command, its numbers, flags, outcome code and revision, what it acted on, and its wait and handling times. A connection still open when koko stops gets no line. A mutation, a refusal or an error is kept in the log at notice, a successful read at debug. The line's public and private parts are set out in [The event log](persistence-and-recovery.md#event-log).

Evidence: `Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift`, `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift`, `Sources/KokoPlatform/CommandSocket/CommandLogLine.swift`, `Sources/KokoCore/Command/CommandPeer.swift`, `Sources/KokoSpaces/AppDelegate.swift:18-23`, `CommandLogLineTests`, `CommandSocketPathTests."the socket is in its own folder in koko's support folder"`, `CommandSocketPathTests."a path longer than 103 bytes is refused"`, `CommandPeerTests."only the server's own uid is let in"`, `LiveCommandSocketTests."a client gets the server's reply"`, `LiveCommandSocketTests."the socket is 0600 in a 0700 folder"`, `LiveCommandSocketTests."a stale socket file is replaced"`, `LiveCommandSocketTests."a socket another server holds is not taken"`, `LiveCommandSocketTests."a request line over 64 KiB is closed without a reply"`, `LiveCommandSocketTests."a line that is not request JSON is closed without a reply"`, `LiveCommandSocketTests."a client that sends nothing is dropped and the next client is answered"`, `LiveCommandSocketTests."stop removes the socket file"`, `LiveCommandSocketTests."a path longer than 103 bytes is neither listened on nor connected to"`

### Exit 69: not running, not responding, protocol mismatch

`corner case` · `tested`

Each case prints one line on standard error and exits 69:

- No socket file, or the connection is refused: "koko: koko is not running".
- No complete reply line within 5 s of the connect, or the connection closes before a reply: "koko: koko is not responding".
- A request whose `protocol` is not 1 gets the error reply `protocol_mismatch`, even when the rest of it does not decode, and the client prints "koko: <message>". A reply whose own `protocol` is not 1 is handled the same way, with the client's own message.
- A socket path longer than 103 bytes: "koko: socket path too long: <path>".

Evidence: `Sources/KokoPlatform/CommandSocket/LiveCommandSocketClient.swift`, `Sources/KokoCore/Command/CommandTransportResult.swift`, `Sources/KokoCore/Command/CommandErrorCode.swift`, `KokoCommandTests."ping with koko not running says so on stderr and exits 69"`, `KokoCommandTests."ping with koko not answering says so and exits 69"`, `KokoCommandTests."a protocol mismatch reply prints its message and exits 69"`, `KokoCommandTests."a socket path that is too long is named and exits 69"`, `LiveCommandSocketTests."no server gives not running"`, `LiveCommandSocketTests."a server that never replies gives not responding within the timeout"`, `LiveCommandSocketTests."a request with another protocol gets protocol_mismatch"`, `CommandRequestTests."another protocol is a mismatch even when the rest does not decode"`, `CommandReplyTests."a reply in another protocol decodes as a protocol mismatch, whatever its other keys"`

### The verify gap

`core` · `tested`

A reply comes after the Engine has written the new state, not after the windows have landed: effects are not awaited (ADR-0005). So `ok: true` means koko recorded the change, and a `koko state` read right after it shows where koko put each window, not where the window is on screen. A window left at its park point, because macOS refused a move, is only logged; the read model has no field for it, so nothing in `koko state` shows it. There is no `--wait` (owner answer, spec Out of Scope). Agents verify by reading `koko state` again, and the skill tells them to tell the owner when a window does not show where it should. `koko focus` cannot be verified this way: the read model has no focused window (see [koko focus moves the keyboard on purpose](#koko-focus-moves-the-keyboard-on-purpose)).

Evidence: `Sources/KokoPlatform/Engine/Engine.swift` (`answer`), `EngineRequestTests."a switch is answered after state.json is written, with the new revision and the display used"`, `EngineRequestTests."koko zone 1 --window front snaps the front window and answers after the write"`. That no field marks a stuck window is read from `Sources/KokoCore/ReadModel/ReadModel.swift`.

### The koko skill

`core` · `untested`

`skills/koko/SKILL.md` is a Claude Code skill (`name: koko`) that teaches an agent the loop: `koko ping`, `koko state` (act only on `source: "live"`), a plan with stable selectors (window key, `id:<n>` or number, a name only with its caveats, zone number, variant number, display key, and the owner's display words mapped through `displays[].name`), `--dry-run`, then the command with `--if-rev` and `--json`, a fresh read and a new plan on `revision_conflict`, and `koko state` again to verify. It states the rules an agent needs (read the state again after `template`, `variant` or `variant-delete`, `--display` with a quoted key on two displays, `--workspace` on the workspace-scoped commands, which may name a hidden workspace, `--window` over the front-window forms, `focusOnly`, a `switch` to a workspace another display shows being refused, `focus-display` to go to a display, `move-workspace` to put a workspace on a display, which hides the one shown there and says in `messages` what the display it left now shows, `swap` to exchange two displays' workspaces, `--if-rev` guarding the preferred displays but not the app rules, no app launches, `delete --yes`, `variant-delete --yes` and no ask rule, names of digits only being a usage error, the agent's own terminal may be parked, the verify gap, the exit and error codes and their `choices`). It also says what the 2026-11-27 agent session (`.scratch/cli-agent-session-gaps/`) tripped on: `displays[].activeWorkspace` and `windows[].zone` are ids and `activeWorkspaceNumber` and `zoneNumber` the numbers to use, when a window is on screen or parked (`visibility` and `leftAlone`, and the three cases where `shown` does not mean koko put the window on screen), each workspace's `preferredDisplay`, dry-running a `move-workspace` that may create a workspace, one workspace per display and what `prefer` steers, that only a template or variant makes a zone an accordion, default names following `renumber`, an arrangement recipe (template, seat, send, show) and what to read when the screen differs from the state, koko's log included. It ends with a worked example on two displays. Every command and flag in it is in the [command index](#command-index).

- `scripts/bundle.sh` copies `skills/koko/` to `koko.spaces.app/Contents/Resources/skills/koko/`, before `scripts/install.sh` signs the app, because `codesign` seals `Contents/Resources` and a file added later fails `--verify --strict`.
- `scripts/install.sh` links `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/koko` to the installed copy, `~/Applications/koko.spaces.app/Contents/Resources/skills/koko`, with `ln -sfn`, and prints `linked <link> -> <target>`. When the path exists and is not a link, it warns on standard error and leaves it alone. The link follows `CLAUDE_CONFIG_DIR` as the shell that runs `install.sh` sees it: when Claude Code uses a config folder that shell does not export, the link lands in `~/.claude/skills` and the skill does not load, so the printed path is what to check.
- The link points at the bundle, not the repository, so the skill always matches the installed binary's commands. A folder at the repository root (`skills/`, not `.claude/skills/`) never loads as a project skill in sessions in this repository.
- The skill shows the settings an agent needs and edits no settings file: the allow rule `Bash(koko *)` (the permission dialog's form; `Bash(koko:*)` matches the same commands), and, when the session is sandboxed, the socket's absolute path in `sandbox.network.allowUnixSockets`. The Claude Code docs, checked on 2026-11-23, say `~` expands in `sandbox.filesystem.*` paths but say nothing for `allowUnixSockets`, so the example spells the path out.

Evidence: `skills/koko/SKILL.md`, `scripts/bundle.sh`, `scripts/install.sh`. The scripts have no test. A real `scripts/bundle.sh` run leaves `SKILL.md` in the bundle, and an ad hoc signed copy of that bundle passes `codesign --verify --strict` (Issue 10 Comments). `scripts/install.sh` was not run: only the owner runs it. A fresh Claude Code session using the skill is release gate item 9, not recorded yet.

### Smoke check on the installed app

`core` · `untested`

`scripts/smoke.sh cli` (`scripts/smoke/cli.py`) drives the installed `koko` on the main display, after `scripts/smoke.sh setup` and with HOME shown there: `ping` answers and `state` is live; a switch to OTHER and back parks and restores setup's windows; an unknown workspace exits 3 with `no_such_workspace`; a `--dry-run` switch replies `changed: true` and leaves the shown workspace and the revision as they were; a stale `--if-rev` exits 5 with `revision_conflict`; `new --name 'smoke cli'` creates a workspace, which then takes `rename`, `template '60 / 40'` (its zone ids checked as new), `send --window` with setup's Terminal window and `zone 2 --window`, each checked against `koko state` and the window's frame; at the end the window goes back to HOME and `delete id:<n> --yes` shows HOME again. In a `finally` it restores `settings.json` byte for byte (or removes it when it did not exist) and relaunches koko to read the restored file.

Evidence: `scripts/smoke/cli.py`, `scripts/smoke.sh`. Not yet run: the spec's release gate (item 9) records it.

## Not covered

- A focused-window field in `koko state`, which would let an agent confirm a `koko focus`. (Why: the read model gives `focusedDisplay` only; Issue 14's open point for the owner.)
- A `rules apply` command that moves the open windows of ruled apps. (Why: rejected in `.scratch/cli-evolution/work/cli-additions-decision.md`, R8; an agent uses `send --window`.)
- `--wait`, an `affected` diff in replies, `apply plan.json` transactions, an exclusive-agent mode, swapping placements, free-frame placement, accordion marks, and turning build mode on or off. (Why: the spec's Out of Scope.)
- Launching an app: no command does, and no effect can. An agent arranges only open windows. (Why: the spec's No launches decision.)
- `koko template`, `koko variant`, `koko variant-add`, `koko variant-rename`, `koko variant-delete`, `koko seat`, `koko unseat`, `koko prefer` and `koko focus` on arrangement B and with the lid closed. (Why: core-tested on fixture A only; the release gate hand-checks arrangement A.)
- Waiting for the windows to land, and a field for a window left at its park point. (Why: [the verify gap](#the-verify-gap), a stated limit.)
- A peer of another user being closed is tested only as the pure uid check; the live tests run as one user. (Why: a second user cannot be faked in a test.)
- The app's own socket at launch and at quit is not tested end to end; the server is tested with a stub handler and with the Engine's `reply(to:app:)` on fakes. (Why: the composition root has no test seam; checked by reading `KokoSpacesApp.init` and `AppDelegate.applicationShouldTerminate`.)

## Multiple displays

- `switch`, `move-workspace`, `swap`, `delete` and `new` require `--display`, with no default (explicit-cli Issue 01; `--display focused` names the focused display); `template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat` and `unseat` require `--workspace` instead and refuse `--display` (explicit-cli Issue 07); `send`, `zone`, `rename`, `show-all`, `rule-set`, `rule-remove` and `prefer` refuse it; `send` and `zone` require `--window` instead, and `--window front` acts on the focused display (explicit-cli Issue 02). `prefer` takes a display selector as its operand and stores the display's key, which does not change with the arrangement, while an ordinal does (`1` is the MacBook in arrangement A and the AW2724HF in B). Core-tested on fixture A and Engine-tested on arrangement A. `focused` is `focusedDisplay ?? main`, as for a hotkey, and `1`...`n` count in reading order, so they shift when the main display changes.
- A switch to a workspace another display shows is `refused`, naming `move-workspace`, `swap` and `focus-display`, and sends no event; the hotkey keeps its focus-only move. Resolver- and Engine-tested on two displays (`CommandResolverTests`, `EngineRequestTests`).
- `focus-display` takes a display selector as its operand and moves the focus there alone. Core-tested on fixture A (`FocusDisplayTests`), resolver-tested on fixture A, Engine-tested on arrangement A. Not checked by hand.
- `move-workspace` moves the workspace from the display that shows it to the display named, as ⌃⌥⌘⇧→ does, hiding the one shown there and filling the display it left by the preferred display, an empty or a new workspace; or switches the named display to a hidden workspace. `swap` swaps the two displays' workspaces. With three displays the third is untouched. Core-tested on fixture A (both directions, from a display that is not focused, show all, the name prompt, preferred displays), on fixture B through the hotkey, with three displays and with one display (`lidClosed`); Engine-tested on fixture A; to be hand-checked on arrangement A (workspace-move-swap Issue 01's hand check). The lid closed during a move and identical monitors are not tested.
- `send --window` restores a window on whichever display shows the target workspace, and `zone --window` uses the layout of the display that shows the window's workspace; both are core-tested on fixture A (`SendTests`, `PutInZoneTests`). A send that lands a window on a display other than its own has "<bundle id> moved to <display name>" in `messages` once and on the HUD (explicit-cli Issue 08): core-tested on fixture A, Engine-tested on arrangement A for both `send` forms and the hotkey; not checked by hand on two monitors. `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `seat` and `unseat` change only the workspace named, shown on the focused display, shown on the other one, or hidden, and a shown one changes on the display that shows it (`WorkspaceScopedEventsTests`, `BuildModeTests."applyTemplate on fixture A changes only the workspace named"`, `VariantTests."the twins on fixture A change only the workspace named"`); resolver-tested on fixture A and Engine-tested on arrangement A for the reply's `display` (explicit-cli Issue 07); not checked by hand on two monitors: a delete of the active variant restores windows only on the display that shows the workspace, and `variant --gather` takes windows only from hidden workspaces, never from the workspace the other display shows (`GatherTests."gather never takes a window from the workspace another display shows"`). The resolver resolves them with build mode on either display (`CommandResolverTests`). Engine-tested on one display; hand-checked on arrangement A in the release gate (item 8), not recorded yet.
- A seat belongs to a workspace's variant, not to a display: `seat` and `unseat` name the workspace, and the zone resolves on whichever display later shows it. Core-tested on fixture A (`SeatsTests."on fixture A a seat event for the AW2724HF's workspace seats it and leaves the MacBook's alone"`, `WorkspaceScopedEventsTests`), Engine-tested on one display, and hand-checked on arrangement A in the release gate (item 8), not recorded yet. Arrangement B, the lid closed and three displays are not tested.
- `focus` uses the window's own display: a window shown on the AW2724HF is focused there whichever display has the focus, the reply names the AW2724HF, and the `activated` that follows makes it the focused display. Core-tested on fixture A (`FocusWindowTests`), resolver-tested on fixture A (`CommandResolverTests`), Engine-tested on one display; hand-checked from a terminal on arrangement A in the release gate (item 8), not recorded yet. Arrangement B and the lid closed are not tested.
- The random-sequence tests send commands on one to three displays (`RandomSequenceTests`, `EngineRandomSequenceTests`), checking invariants.
- Hand checks: release gate items 3 (arrangement A) and 4 (arrangement B, then the lid closed) are not recorded yet. `scripts/smoke.sh cli` acts on the main display only. Three displays are not checked.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| `1` | `protocol` of every request and reply | `Sources/KokoCore/Command/CommandProtocol.swift` (`version`) |
| `socket/koko.sock` in `dev.diegorv.koko-spaces` | The socket's path in Application Support | `Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift`, `Sources/KokoCLI/KokoCLI.swift` (`bundleID`) |
| 0700, 0600 | Modes of the `socket/` folder and the socket file | `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift` (`start`, `bindListener`) |
| 103 bytes | Longest socket path | `Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift` (`maxLength`) |
| 64 KiB | Longest request line | `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift` (`maxLineLength`) |
| 2 s | A client that sends nothing is dropped | `LiveCommandSocketServer.init` (`idleTimeout`) |
| 5 s | The client waits for a reply after the connect | `LiveCommandSocketClient.init` (`timeout`) |
| 3 | Exit status: no such workspace, display, zone, template, variant or window, `ambiguous` | `Sources/KokoCore/Command/CommandErrorCode.swift` |
| 4 | Exit status: `not_trusted`, `not_ready`, `refused`, `shutting_down` | `Sources/KokoCore/Command/CommandErrorCode.swift` |
| 5 | Exit status: `revision_conflict` | `Sources/KokoCore/Command/CommandErrorCode.swift` |
| 69 | Exit status: not running, not responding, protocol mismatch, path too long | `Sources/KokoCore/Command/CommandTransportResult.swift`, `Sources/KokoCore/Command/CommandErrorCode.swift` |
| `Contents/Resources/skills/koko` | Where the bundle holds the koko skill | `scripts/bundle.sh` |
| `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/koko` | Where `scripts/install.sh` links the skill | `scripts/install.sh` |

## Divergences

- None found. The commands, flags, selectors, reply keys and exit codes of Issues 01-11 match `.scratch/cli-evolution/spec.md`'s Contract; the exit-2 row here lists more cases than the spec's, all of them usage errors the client decides.

## Open points

- `scripts/smoke.sh cli` and release gate items 1-10 have not run on the installed app.
- `rule-set` and `prefer` refuse a number no workspace has (`no_such_workspace`), while the Settings window's Apps page offers every number from 1 to 9; and a `prefer` reply's `display` is null, so an agent learns the stored slot from `koko rules`. Both are the approved contract's defaults (Issue 11 Comments, open points for the owner).
- Whether `sandbox.network.allowUnixSockets` expands `~` is not documented; the skill's example uses the absolute path.
- What `koko ping` prints when a sandbox blocks the socket is not checked; the skill says it can look like koko is not running.
- `scripts/install.sh` links the skill where `CLAUDE_CONFIG_DIR` points in its own shell; a Claude Code that uses another config folder does not see the skill. Release gate item 9 confirms where the link went.
