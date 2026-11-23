# 06: koko rename, koko delete and koko show-all

**What to build:** Three commands on Issue 04's contract: the parser, the `CommandResolver`, the reply and the exit codes. Each resolves to an Event that exists today. No Event is added, and `state.json` and `settings.json` do not change. Each takes `--json`, `--dry-run` and `--if-rev <revision>` through Issue 04's path. Busy, trust and ready are checked as they are for `switch`.

`koko rename <workspace> <name>` resolves to `.rename(id, to: name)`:
- It takes exactly two positionals. A name with spaces is quoted in the shell. A third positional, or a missing name, is a usage error (exit 2).
- The client refuses a name that is blank after trimming whitespace and newlines with a usage error (exit 2), `koko: rename needs a name`, and never connects.
- The name is sent as typed. The core trims it (`rename` rule).
- Any workspace selector works (`1`...`9`, `id:<n>`, a name).
- Renaming a workspace to the name it already has is `ok`, `changed: false`. This comes from Issue 02's revision key, and no code is needed for it.
- The reply's `display` is null. The command takes no `--display`, and passing one is a usage error.
- The core does not refuse a duplicate name (docs/spec/workspaces.md "Workspace names may repeat"). A later name selector that matches two workspaces reports `ambiguous` (Issue 04).

`koko delete <workspace> --yes [--display <display>]` resolves to `.delete(id, display: <the resolved display>)`:
- Without `--yes` and without `--dry-run`, it is a usage error (exit 2), `koko: delete needs --yes`, and it never connects. `--dry-run` with or without `--yes` is allowed. `--yes` is accepted by `delete` only. On any other command it is an unknown flag.
- The display defaults to `focused`, as for `switch`. The resolver always sends a connected display, never nil.
- The resolver calls `state.deleteDestination(of: id, on: display)`. When that is nil, the command is `refused` (exit 4) with the reason `koko keeps at least one workspace per display` (workspaces ≤ displays, OQ-5).
- The other nil case of `deleteDestination` never reaches this check. That case is the workspace Cancel returns to while the name prompt is open. Issue 04's busy check already refuses every mutation while `state.namePrompt != nil`, so the CLI answers `busy` there. An unknown workspace is `no_such_workspace`, before this check.
- On success, and in a dry run, `messages` holds one line that names the workspace receiving the windows. It is worded exactly as the delete confirmation alert's second line, for example `Its windows stay on screen and move to “Code”.` or `Its windows come back on screen and move to “Code”.` It is a command-layer line: the HUD never shows it (spec, Reply, which lists it).
- The app's alert is not shown, because `--yes` is the confirmation (roadmap decision 11). The reply's `display` is the delete's display.

`koko show-all` resolves to `.showAll`:
- It takes no positional and no `--display` (a usage error). The reply's `display` is null.
- The first `show-all` replies `changed: true`, because Issue 03 puts `showingAll` in the read model and so in the revision key (spec, Revision). Running it while show all is on is `ok`, `changed: false`, because the second `showAll` changes nothing.
- Leaving show all is `koko switch`, because the core has no "show all off" event. The help text and `docs/spec/cli.md` say so.

**Files:** `CommandParser` and `CommandResolver`, in KokoCore where Issues 01 and 04 put them; `Sources/KokoCore/ReadModel/KokoCommand.swift` (help text); `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift`; `Tests/KokoCoreTests/CommandParserTests.swift`, `Tests/KokoCoreTests/CommandResolverTests.swift`, `Tests/KokoPlatformTests/EngineRequestTests.swift`; `docs/spec/cli.md`, `docs/spec/workspaces.md`.

**Blocked by:** 04

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Commands, Workspace selector, Display selector, Reply, Error codes and exit codes, Busy) and Implementation Decisions (Pure parts in KokoCore, No ask rule). The relay agent reads only the docs in `.agent-relay-lite/config.json` and this Issue, so open the spec.
- Line numbers are from main at e4cd69e. Issues 01-04 land before this one and may shift them. Find the code by the names given if it moved.

What the core does today (KokoCore):
- `Event.rename(WorkspaceID, to: String)` is at `Sources/KokoCore/Events/Event.swift:73-74`, `.showAll` at `:75-77`, and `.delete(WorkspaceID, display: DisplayID?)` at `:78-82`. They are handled at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:119-125`. For `.delete`, a nil or disconnected display falls back to `targetDisplay` (`:125`). The resolver never relies on that fallback.
- The `rename` rule is at `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:95-106`. It trims, ignores a blank name or an unknown id, and never changes the number. It also closes the name prompt when that prompt asks about the workspace (`:101`). The CLI never reaches that case, because busy refuses while the prompt is open.
- `deleteDestination(of:on:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:12-22`. It returns nil:
  - while `workspaces.count <= displays.count` (`:13`);
  - for an unknown workspace (`:14`);
  - when the display shows nothing (`:13`);
  - for the build display's `previous` while the name prompt is open (`:17-18`).

  The `delete` rule is at `:43-81`. It is a silent `[]` when the destination is nil (`:45`, `:48`). Reuse `deleteDestination` and do not copy its rules into the resolver. The status menu already decides the same way (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift:238-241`).
- The `showAll` rule is at `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:9-15`, and `restoreEveryParkedWindow` at `:17-27`. The first `showAll` sets `desk.view = .showingAll`, which the schema 6 key sees through `showingAll` (Issue 03); restoring parked windows alone would not move it, because the read model shows no parked state. A second `showAll` finds no parked window and the same view, so the state and the revision key stay the same.

The destination wording:
- `DeleteConfirmationModel` (`Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift:19-36`) builds `message` ("Delete “name”?") and `detail` (the line that names the destination, `:32-35`). It takes the display from `state.targetDisplay` (`:20`), but `koko delete --display` can name another display.
- Add `package init?(_ state: WorkspaceState, deleting workspace: WorkspaceID, on display: DisplayID)` that holds today's body. The existing `init?(_:deleting:)` calls it with `state.targetDisplay`, returning nil when that is nil. `DeleteConfirmationModelTests` then pass unchanged.
- The resolver builds the model from the state before the delete, with the resolved display, and returns `[model.detail]` as its messages. It reuses the text, not the alert. A nil model means `deleteDestination` is nil, which is the refusal above, so the resolver needs only one nil check.
- The reply's `messages` holds the resolution's command-layer lines first, then the core's announce texts (spec, Reply). Issue 02's `EngineResolution` already carries `messages` and puts them first, for a real run and a dry run alike, so the resolver returns the destination line as its messages and nothing in the Engine changes. `.delete` produces no announce text, so the reply's messages are that one line.

The app's alert:
- When the app's own delete alert is open (`Sources/KokoSpaces/DeleteConfirmation.swift:10-22`) and a CLI delete lands, the alert's Delete re-checks with `isCurrent(in:)` (`DeleteConfirmationModel.swift:41-43`, called at `DeleteConfirmation.swift:20`).
- If the CLI deleted the same workspace, `deleteDestination` is now nil, so the alert's Delete does nothing. If the CLI changed what any display shows, the alert's Delete also does nothing. No code is needed. `docs/spec/workspaces.md` "A switch during the delete alert cancels the delete" (`:146`) gains one sentence saying a CLI delete or switch has the same effect.
- The delete alert is not one of Issue 04's busy prompts, and this Issue does not make it one.

Reply `display`:
- `rename` and `show-all` give null. Issue 04's resolution carries a nil display for them.
- `delete` gives the key of the display it resolved.

Help text:
- `KokoCommand.help` gains the three commands and the `--yes` rule.
- The pinned help tests (`Tests/KokoCoreTests/KokoCommandTests.swift:64-95`) compare against `KokoCommand.help` itself, or check substrings that stay. They pass unchanged.

Test first, using `Fixtures.launchedState(displays: Fixtures.arrangementA, ...)` for fixture A (the MacBook main, with the AW2724HF above):
- `CommandParserTests."rename needs a name that is not blank"` (`@Test(arguments:)`):
  - `["rename", "2", "Mail"]` parses;
  - `["rename", "2"]`, `["rename", "2", ""]`, `["rename", "2", "  \n"]` and `["rename", "2", "Mail", "extra"]` are usage errors (exit 2), and the blank cases say `rename needs a name`;
  - `["rename", "2", "Mail", "--display", "main"]` is a usage error.
- `CommandParserTests."delete without --yes is a usage error, with --dry-run it is not"` (`@Test(arguments:)`):
  - `["delete", "3"]` is a usage error saying `delete needs --yes`;
  - `["delete", "3", "--yes"]`, `["delete", "3", "--dry-run"]` and `["delete", "3", "--yes", "--display", "main", "--json"]` parse;
  - `["switch", "2", "--yes"]` and `["show-all", "--display", "main"]` are usage errors.
  - Extend the `KokoCommandTests` "never ask koko" case (Issue 01's `didAsk` flag) with `["delete", "3"]` and `["rename", "2", " "]`.
- `CommandResolverTests."rename resolves to rename with the workspace id"`:
  - `rename 2 Mail` gives `[.rename(<id of 2>, to: "Mail")]` and a nil display;
  - `rename id:<n> Mail` gives the same for that id.
- `CommandResolverTests."a delete koko refuses gives the reason"` (table):
  - On fixture A with two workspaces (as many as displays), `delete 2 --yes` is `refused` with the reason `koko keeps at least one workspace per display`, and no events are returned.
  - With a third workspace and the name prompt open, deleting the build display's `previous` is `busy`, from Issue 04's check, and `deleteDestination` is never reached. This row pins the order, so the name-prompt case can never be answered with the wrong reason.
- `CommandResolverTests."a delete names the workspace the windows move to"`. On fixture A, with three workspaces and the focus on the AW2724HF:
  - deleting the workspace the AW shows, with no `--display`, gives `[.delete(id, display: <AW id>)]`, the AW as display, and messages `["Its windows stay on screen and move to “<its previous's name>”."]`;
  - deleting the hidden workspace with `--display main` gives the MacBook as display and messages `["Its windows come back on screen and move to “<the MacBook's workspace's name>”."]`.

  Each line equals `DeleteConfirmationModel(state, deleting:on:)?.detail` for the same display.
- `EngineRequestTests."koko delete moves the windows to the destination and answers after the write"`:
  - The `FakeRuntimeStateFile` write is held, and `CallLog` records the order. The reply arrives only after the write.
  - Afterwards, `engine.state` has the deleted workspace's members in the destination with free placements, and the workspace is gone.
  - The reply has `changed: true`, the moved revision, the display, and the destination line in `messages`.
  - A `--dry-run` of the same delete on a fresh engine gives the same `messages` and `changed: true`, keeps the revision, writes nothing and dispatches nothing.
- `EngineRequestTests."koko show-all restores every parked window and a second show-all changes nothing"`:
  - The first perform gives `changed: true` (from `showingAll` in the key), the revision moves by one, `engine.readModel()` has `showingAll: true`, and `FakeWindowSystem.calls` gains a restore for each parked window at its last shown frame.
  - The second gives `changed: false`, the same revision and no new calls.
- `EngineRequestTests."koko rename to the name it has answers changed false"`:
  - `rename 1 <its current name>` gives `ok`, `changed: false`, the same revision and a null display;
  - a new name gives `changed: true`.

- [ ] Test first (SW-20): every case named in Notes fails before the change and passes after.
- [ ] Guard (passes before and after): `DeleteTests`, `DeleteConfirmationModelTests` and `ShowAllTests` pass unchanged. So do `StatusMenuModelTests` and the `KokoCommandTests` help cases. The menu's Delete and its alert behave as before.
- [ ] `docs/spec/cli.md` gains:
  - `rename`, with the blank-name usage error, the null display, and the note that names may repeat so a later name selector can be `ambiguous`;
  - `delete`, with the `--yes` rule, the refusal reason, the `busy` answer while the name prompt is open, the destination line in `messages`, and the note that the app's alert is not shown;
  - `show-all`, with leaving it through `koko switch`.

  Each gets its evidence (files and test names). `docs/spec/workspaces.md` "Delete ▸ deletes any workspace after a confirmation" (`:115`) links to it and says the CLI's `--yes` stands in for the alert. The sentence on the delete alert at `:146` is added as described in Notes.
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (owner, arrangement A, back up `settings.json` first and restore it byte for byte at the end; never close or quit Herdr or T3 Code):
  - `koko rename 3 Mail` renames it in the menu and the bar;
  - `koko delete Mail` exits 2 and changes nothing;
  - `koko delete Mail --dry-run --json` names the destination in `messages` and moves nothing;
  - `koko delete Mail --yes` deletes it, and its windows join the destination;
  - with only as many workspaces as displays, `koko delete 2 --yes` exits 4 with the reason;
  - `koko show-all --json` shows every parked window and says `changed: true`, `koko state` has `showingAll: true`, a second `koko show-all --json` says `changed: false`, and `koko switch 1` ends it.

## Comments
