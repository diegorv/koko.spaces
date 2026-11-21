# 02: The desk is kept per display, with one display today

**What to build:** A refactor with no behaviour change, plus the first `state.json` migration (ADR-0010). Today `Desk` holds one `active` and one `previous` (`Sources/KokoCore/Workspace/Desk.swift:2-13`). After this Issue it holds maps keyed by `DisplayID`. Only the main display has an entry, so koko behaves exactly as in MVP 02. Line numbers below are from main at 9320820.

The desk:
- `Desk` becomes `shown: [DisplayID: WorkspaceID]`, `previous: [DisplayID: WorkspaceID]`, `returning: [DisplayID: WorkspaceID]` and the unchanged `view`. `DeskView` stays a raw-value String enum (`DeskView.swift:3-7`). `DisplayID` keys already encode as `uuid#index` (`Sources/KokoCore/Displays/DisplayID.swift:30-39`).
- Keys are display ids, never "main": `isMain` moves to the AW2724HF when the lid closes.
- `adoptDisplays` (`WorkspaceState+DisplayChange.swift:20-115`) re-keys the desk when the main display's id changes: `shown[oldMain]` and `previous[oldMain]` move to the new main display's key, including when the old main is gone (a lid close). Today it writes nothing to the desk, because the desk has no display. Without the re-key, after a lid close, a lid open or A to B, `activeWorkspace` is nil, `reassertDeskOnNewDisplays` returns nothing (`:125`), invariant 1 fails, and a relaunch from that saved state runs a first launch over every workspace (`WorkspaceState+Handle.swift:14`). Relaunch reaches `adoptDisplays` through `observe` (`WorkspaceState+Relaunch.swift:50`), so a lid change while koko was stopped is covered too.
- `isLaunched` (`!desk.shown.isEmpty`) replaces every `desk.active == nil` or `!= nil` check: `WorkspaceState+Handle.swift:8`, `WorkspaceState+Observed.swift:26`, `WorkspaceState+Relaunch.swift:142`, `WorkspaceState+BuildMode.swift:21`, `WorkspaceState+ShowAll.swift:10` and `BarSnapshot.swift:67`.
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
- An `active` with no main display throws. The Engine then sets the file aside as `state.json.bad` (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:20-22`).

Invariants (`WorkspaceState+Invariants.swift:11-19`, `Invariant.swift:4`):
- Invariant 1 becomes: every value of `shown` and `previous` names an existing workspace, and after launch `shown` has exactly one key, the main display's.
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
- ADR-0005 writes the state before the effects, so a bad migration becomes permanent at the first launch. That is why the real-fixture test comes first. `Package.swift` declares no test resources, so the v1 fixture is a raw string literal in the test support folder. Take it from the owner's MVP 02 `state.json`, with titles and bundle ids replaced.
- Existing codec tests whose premise is the schema number change in form, not in meaning:
  - `a schema version other than the current one, with no migration to it, is undecodable` (`RuntimeStateCodecTests.swift:222`, arguments `[0, 2, 99]`): 2 is now the current version, so it becomes `[0, 3, 99]`.
  - `an older file goes through each migration step in order` (`:260`) and `a file at a later version goes only through the steps after it` (`:276`) encode the current state and inject their own migrations. They set `schemaVersion` to 1 and 2 explicitly.
  - `a missing optional field decodes to its default` (`:206`) removes `desk.previous`, which now decodes as an empty map.
- `KokoCommandTests.swift:44-46` keeps `{"schemaVersion": 1}` undecodable through the "missing desk passes through" rule. Its assertions do not change.
- `HotkeyService.swift:83` reads only `desk.view`, so it does not change. The plan listed it, but nothing in it reads the active workspace.
- `LiveDisplayProvider.swift:28-30` already subtracts `barTopInset` from every visibleFrame. The fixtures use the visibleFrames without an inset (inset 0).
- The MacBook's visibleFrame in B and the AW2724HF's when the lid is closed were never measured (Issue 03 adds visibleFrame to `probe.swift`). Use the menu bar alone: (242,1113,1470,923) and (0,30,1920,1050). Correct them when Issue 03 measures them.
- Rolling back to an MVP 02 build cannot read schema 2. That build sets the file aside as `state.json.bad` and starts fresh, so every workspace is lost. There is no backup, by scope decision. The spec says so.
- Multiple displays: no behaviour change. Only the main display has a desk entry, and windows on another display stay untracked, as in MVP 02. Core-tested. The smoke suite runs in arrangement A only.

- [ ] Test first (SW-20), failing on main: `RuntimeStateCodecTests` decodes a real v1 `state.json` fixture (an anonymised MVP 02 state with zoned and parked windows, two display configurations and a non-null `previous`). The result is the v2 desk with `shown` and `previous` under the main display's `uuid#index` key, an empty `returning`, and every workspace, arrangement and window unchanged.
- [ ] Test first: on fixtures A, B and lid closed, a lid close, a lid open, A to B and B to A keep the same workspace in `shown[main]`. After each, `shown` has one key, the new main display's, `activeWorkspace` is unchanged, invariant 1 holds, and the effects are those of MVP 02. A relaunch from the state saved after a lid close resumes every workspace instead of running a first launch.
- [ ] Test first: codec tests cover v1 files whose view is `normal`, `building` and `showingAll`. They also cover a v1 file with a null active (empty `shown`), one with a null `previous` (empty `previous` map), one with no `desk` (undecodable as before), one with an active but no main display (the step throws), and a v2 round trip.
- [ ] Test first: `InvariantTests` has "the checker reports" tests for invariant 1 in its per-display form (a `shown` key that is not the main display, and a value naming a missing workspace) and for two displays showing the same workspace.
- [ ] A test decodes the v1 strings `"normal"`, `"building"` and `"showingAll"` into `DeskView`. Its encoding is unchanged.
- [ ] `KokoCommandTests` still treats `{"schemaVersion": 1}` and `{"schemaVersion": 99}` as undecodable, with the same assertions.
- [ ] The `BarSnapshotTests` and `ReadModelTests` golden JSON is unchanged byte for byte. The three random-sequence seeds (`RandomSequenceTests.swift:6`) draw the same events and keep their guard counters.
- [ ] `docs/spec/persistence-and-recovery.md` states schema 2 and the v1 → v2 step (today `:123` and `:213` say version 1 with no steps). It also states that rolling back to an MVP 02 build sets the file aside and loses every workspace.
- [ ] Manual check after install (owner, arrangement A; recorded in Comments): install the branch over the owner's MVP 02 `state.json`. Every workspace, name, zone layout and parked window survives, and `koko state` succeeds. `scripts/smoke.sh` setup, desk_check, parking, zones, prompts and race pass.
- [ ] The typecheck check and the full suite pass, with no existing assertion weakened.

## Comments
