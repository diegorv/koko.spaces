# 02: The desk is kept per display, with one display today

**What to build:** A refactor with no behaviour change, plus the first `state.json` migration (ADR-0010). Today `Desk` holds one `active` and one `previous` (`Sources/KokoCore/Workspace/Desk.swift:2-13`). After this Issue it holds maps keyed by `DisplayID`. Only the main display has an entry, so koko behaves exactly as in MVP 02. Line numbers below are from main at 9320820; the source is the same at f63ce5a.

Precondition (met 2026-11-21): the anonymised v1 capture is `MVP02StateCapture.json` in `Tests/KokoCoreTests/Support/MVP02StateCapture.swift`, taken on the MVP 02 build after `scripts/smoke.sh setup` and one window snapped into a zone. It holds workspace 1 with TextEdit (zoned) and Calculator, workspace 2 with a parked Finder window, two displays and a non-null `previous`. The MacBook keeps `Fixtures.mainDisplay`'s UUID; the AW2724HF's UUID and the boot session are placeholders; the titles are the smoke windows'. The owner's live file cannot serve as it is: on 2026-11-21 it holds no windows and no members in each of its three workspaces, and the first launch of any build of this Issue rewrites it as v2. Without the capture this Issue is not launched. If it starts without it, the build stops, changes no file and says so.

The desk:
- `Desk` becomes `shown: [DisplayID: WorkspaceID]`, `previous: [DisplayID: WorkspaceID]`, `returning: [DisplayID: WorkspaceID]` and the unchanged `view`. `DeskView` stays a raw-value String enum (`DeskView.swift:3-7`). `DisplayID` keys already encode as `uuid#index` (`Sources/KokoCore/Displays/DisplayID.swift:30-39`).
- Keys are display ids, never "main": `isMain` moves to the AW2724HF when the lid closes.
- `adoptDisplays` (`WorkspaceState+DisplayChange.swift:20-115`) re-keys the desk when the main display's id changes: `shown[oldMain]` and `previous[oldMain]` move to the new main display's key, including when the old main is gone (a lid close). Today it writes nothing to the desk, because the desk has no display. Without the re-key, after a lid close, a lid open or A to B, `activeWorkspace` is nil, `reassertDeskOnNewDisplays` returns nothing (`:125`), invariant 1 fails, and a relaunch from that saved state runs a first launch over every workspace (`WorkspaceState+Handle.swift:14`). Relaunch reaches `adoptDisplays` through `observe` (`WorkspaceState+Relaunch.swift:50`), so a lid change while koko was stopped is covered too.
- A first launch whose observation has no main display creates Workspace 1 and leaves `shown` empty. Today `firstLaunch` sets `desk.active` whatever the displays (`WorkspaceState+Handle.swift:88-95`). When `adoptDisplays` later meets an empty `shown`, it puts the first workspace (by number, then creation order) under the new main display's key.
- `isLaunched` is `!workspaces.isEmpty`, not `!desk.shown.isEmpty`, and it replaces every `desk.active == nil` or `!= nil` check: `WorkspaceState+Handle.swift:8`, `WorkspaceState+Observed.swift:26`, `WorkspaceState+Relaunch.swift:142`, `WorkspaceState+BuildMode.swift:21`, `WorkspaceState+ShowAll.swift:10` and `BarSnapshot.swift:67`. With `!desk.shown.isEmpty`, a first launch with no main display would leave koko dead: `handle` drops every event except `launched` (`:8-10`), and the Engine sends `launched` once (`Sources/KokoPlatform/Engine/Engine+Launch.swift:12-28`). `RandomEvents.observation()` returns no displays 3% of the time, `launched()` included (`Tests/KokoCoreTests/Support/RandomEvents.swift:596`, `:261-265`).
- `activeWorkspace` (`WorkspaceState.swift:57-59`) means "the workspace shown on the main display". Every other read of `desk.active` or `desk.previous` goes through the main display's entry: `WorkspaceState+Switch.swift`, `+Delete.swift`, `+Send.swift`, `+Cycle.swift`, `+Activated.swift`, `+Membership.swift`, `+BuildMode.swift`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:55`, `DeleteConfirmationModel.swift:22-36`, `NamePromptModel.swift:47-49`, `StatusMenuModel.swift:149` and `:175`, `ReadModel.swift:91`, `BarSnapshot.swift:68` and `Engine+Rename.swift:8`. A switch writes `shown[main]` and `previous[main]`.
- `WorkspaceState()` (`WorkspaceState.swift:45`) starts with empty maps.
- `Desk` decodes a missing `previous` or `returning` as an empty map. The codec comment at `RuntimeStateCodec.swift:26-27` says a missing optional field decodes to nil; reword it to say that `desk.previous` and `desk.returning` decode to an empty map.

Display arguments:
- `assertDesk()` (`WorkspaceState+Switch.swift:120-145`) becomes `assertDesk(on:)`. Every caller passes the main display.
- `parkPosition(of:on:)` (`:149-158`) keeps its shape.
- `frame(of:in:on:)` (`:163-171`) looks the zone layout up by the placement's display, as it does today. It maps the zone into the visible frame of the display passed in. Rename the parameter from `main` and fix the doc comment, which says "main display".

Migration v1 → v2 (`RuntimeStateCodec.migrations`, `RuntimeStateCodec.swift:13`, empty today):
- Find the element of `displays` whose `isMain` is true, and build its key `"<uuid>#<index>"` from its `id` object.
- Move `desk.active` to `desk.shown[key]` and `desk.previous` to `desk.previous[key]`. Start `returning` empty. Leave the rest of the file untouched.
- A null or missing `previous` gives an empty `previous` map, never `previous[key] = null`, which would not decode and would send the file to `state.json.bad`.
- A null or missing `active` gives an empty `shown`. Such a file then launches as a first launch, as today (`WorkspaceState+Handle.swift:14`).
- A file with no `desk` passes through unchanged, so it stays undecodable as before.
- An `active` with no main display throws. The Engine then sets the file aside as `state.json.bad` (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:20-23`).

Invariants (`WorkspaceState+Invariants.swift:11-19`, `Invariant.swift:4`):
- Invariant 1 becomes: every value of `shown`, `previous` and `returning` names an existing workspace. After launch, `shown` has exactly one key, the main display's, when `displays` has a main display, and no key otherwise.
- New invariant: the values of `shown` are distinct.
- Invariant 8 (`:89-92`) stays. Issue 03 widens invariant 1 to every connected display.

Fixtures:
- In `Tests/KokoCoreTests/Support/Fixtures.swift`, add the owner's arrangements beside `mainDisplay` and `sideDisplay`.
- Arrangement A: the MacBook at (0,0,1470,956) with visibleFrame (0,33,1470,857), main, and the AW2724HF at (-242,-1080,1920,1080) with visibleFrame (-242,-1050,1920,1050).
- Arrangement B: the AW2724HF main at (0,0,1920,1080) with visibleFrame (0,30,1920,1050), and the MacBook at (242,1080,1470,956).
- Lid closed: the AW2724HF alone, as main, at (0,0,1920,1080).
- Add one shared Engine display fixture with the same values, in a new `Tests/KokoPlatformTests/Support/OwnerDisplays.swift`. Engine tests define their displays one by one today (for example `RandomEngineRun.swift:48-58`).

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift, Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Sources/KokoCore/NamePrompt/NamePromptModel.swift, Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift, Sources/KokoCore/Drag/, Sources/KokoPlatform/Engine/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/persistence-and-recovery.md

**Blocked by:** 01

**Status:** ready-for-agent

**Notes:**

- The 56 reads of `desk.active`, `desk.previous` and `activeWorkspace` in 24 source files on main at 9320820 change, and so do the 31 `Desk(` calls in the core tests and the desk reads in four Engine test files (`EngineEffectsTests`, `EngineDispatchTests`, `EngineMenuTests`, `EngineHotkeyTests`). All of these changes are mechanical. Keep this diff free of behaviour changes, so that no failure can pass for an intended change.
- ADR-0005 writes the state before the effects, so a bad migration becomes permanent at the first launch. That is why the real-fixture tests come first. `Package.swift` declares no test resources, so the v1 fixture is the raw string literal of the Precondition. Properties the capture lacks (a second display configuration, a non-null `previous`, a parked or zoned window) come from a synthetic v1 file built in the test.
- Existing codec tests whose premise is the schema number change in form, not in meaning. Each is recorded in the Comments:
  - `a schema version other than the current one, with no migration to it, is undecodable` (`RuntimeStateCodecTests.swift:222`, arguments `[0, 2, 99]`): 2 is now the current version, so it becomes `[0, 3, 99]`.
  - `an older file goes through each migration step in order` (`:260`) and `a file at a later version goes only through the steps after it` (`:276`) encode the current state and inject their own migrations. They set `schemaVersion` to 1 and 2 explicitly.
  - `a missing optional field decodes to its default` (`:206`) removes `desk.previous`, which now decodes as an empty map.
  - `RuntimeStateCodecTests.swift:91` expects `schemaVersion == 1`: it expects `RuntimeStateCodec.currentSchemaVersion`. `:147` expects `desk["active"] == 1`: it checks `desk["shown"][<main key>] == 1`.
  - `EngineRuntimeStateTests.newerSchemaVersion` (`:93-97`) replaces `"schemaVersion" : 1` with 2. Once the current version is 2 that replacement matches nothing, the bytes decode, and the set-aside test fails at `file.badContents == bytes`. It builds its replacement from `RuntimeStateCodec.currentSchemaVersion` (current → current + 1), so later schema steps never break it.
- `KokoCommandTests.swift:44-46` keeps `{"schemaVersion": 1}` undecodable through the "missing desk passes through" rule. Its assertions do not change.
- `HotkeyService.swift:83` reads only `desk.view`, so it does not change. The plan listed it, but nothing in it reads the active workspace.
- `LiveDisplayProvider.swift:28-30` already subtracts `barTopInset` from every visibleFrame. The fixtures use the visibleFrames without an inset (inset 0).
- The MacBook's visibleFrame in B and the AW2724HF's when the lid is closed were never measured. Issue 03 adds visibleFrame to `probe.swift`, and the owner reads both in Issue 03's manual check. Use the menu bar alone: (242,1113,1470,923) and (0,30,1920,1050). Correct them in Issue 04.
- Rolling back: an MVP 02 build cannot read schema 2. It sets the file aside as `state.json.bad` and starts with no workspaces. The v2 file can be restored from `state.json.bad` until the next set-aside overwrites it: quit koko, rename it back to `state.json` and reinstall the MVP 03 build. Rolling back to an earlier MVP 03 build of the same schema (the builds of Issues 02 to 11 all read schema 2) is unsupported; move `state.json` aside by hand first. There is no backup, by scope decision. The spec says so.
- Multiple displays: no behaviour change. Only the main display has a desk entry, and windows on another display stay untracked, as in MVP 02. Core-tested. The smoke suite runs in arrangement A only.

- [ ] Test first (SW-20), failing on main: `RuntimeStateCodecTests` decodes the owner's v1 capture (Precondition) and a synthetic v1 file with zoned and parked windows, two display configurations and a non-null `previous`. Each gives the v2 desk with `shown` and `previous` under the main display's `uuid#index` key, an empty `returning`, and every workspace, arrangement and window unchanged.
- [ ] Test first: the v1 capture, decoded and handled as `.launched` with an observation of arrangement A, of the laptop alone and of the lid closed, resumes in each case: no first launch runs, `shown[main]` keeps the same workspace, and the invariants hold.
- [ ] Test first: on fixtures A, B and lid closed, a lid close, a lid open, A to B and B to A keep the same workspace in `shown[main]`. After each, `shown` has one key, the new main display's, `activeWorkspace` is unchanged, invariant 1 holds, and the effects equal literal arrays the builder captured on main at f63ce5a (the Comments name the commit). A relaunch from the state saved after a lid close resumes every workspace instead of running a first launch.
- [ ] Test first: a first launch whose observation has no main display creates Workspace 1 and leaves `shown` empty, and the next events are handled. A following observation on `Fixtures.mainDisplay` gives the MVP 02 result, with Workspace 1 in `shown[main]`.
- [ ] Test first: codec tests cover v1 files whose view is `normal`, `building` and `showingAll`. They also cover a v1 file with a null active (empty `shown`), one with a null `previous` (empty `previous` map), one with no `desk` (undecodable as before), one with an active but no main display (the step throws), and a v2 round trip.
- [ ] Test first: `InvariantTests` has "the checker reports" tests for invariant 1 in its per-display form (a `shown` key that is not the main display, and a value of `shown`, `previous` or `returning` naming a missing workspace) and for two displays showing the same workspace, where the checker reports the new invariant, and invariant 1 for the extra key.
- [ ] A test decodes the v1 strings `"normal"`, `"building"` and `"showingAll"` into `DeskView`. Its encoding is unchanged.
- [ ] `KokoCommandTests` still treats `{"schemaVersion": 1}` and `{"schemaVersion": 99}` as undecodable, with the same assertions. `EngineRuntimeStateTests.newerSchemaVersion` builds its replacement from `RuntimeStateCodec.currentSchemaVersion`.
- [ ] The `BarSnapshotTests` and `ReadModelTests` golden JSON is unchanged byte for byte. The three random-sequence seeds (`RandomSequenceTests.swift:6`) keep their guard counters, and the Comments record that a per-step event log of seeds 1, 42 and 20_261_117 is identical on main and on the branch, with the command used.
- [ ] `Tests/KokoPlatformTests/Support/OwnerDisplays.swift` defines arrangements A, B and lid closed with the same frames and visibleFrames as `Tests/KokoCoreTests/Support/Fixtures.swift`.
- [ ] `docs/spec/persistence-and-recovery.md` states schema 2 and the v1 → v2 step (today `:123` and `:213` say version 1 with no steps). Its list of what is saved (`:11`) says the desk is `shown`, `previous` and `returning`, keyed by display id, plus the view. It states that after a rollback to an MVP 02 build the v2 file sits in `state.json.bad` and can be restored by hand before any other set-aside, and that rolling back to an earlier MVP 03 build of the same schema is unsupported unless `state.json` is moved aside by hand first.
- [ ] Manual check after install (owner, arrangement A; recorded in Comments): first copy `state.json` aside by hand (a step of this check, not a product backup). Install the branch over the owner's MVP 02 `state.json`. Every workspace, name, zone layout and parked window survives, and `command koko state` succeeds. `scripts/smoke.sh` setup, desk_check, parking, zones, prompts and race pass.
- [ ] The typecheck check and the full suite pass, with no existing assertion weakened.

## Comments
