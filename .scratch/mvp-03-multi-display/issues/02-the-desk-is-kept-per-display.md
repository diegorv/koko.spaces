# 02: The desk is kept per display, with one display today

**What to build:** A refactor with no behaviour change, plus `state.json` schema 2 with no migration (ADR-0010; the owner chose on 2026-11-21 to start `state.json` from zero). Today `Desk` holds one `active` and one `previous` (`Sources/KokoCore/Workspace/Desk.swift:2-13`). After this Issue it holds maps keyed by `DisplayID`. Only the main display has an entry, so koko behaves exactly as in MVP 02. Line numbers below are from main at 9320820; the source is the same at f63ce5a.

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

No migration (owner, 2026-11-21: start `state.json` from zero):
- `RuntimeStateCodec.migrations` (`RuntimeStateCodec.swift:13`, empty today) gets one step, v1 → v2, that converts nothing: it throws `RuntimeStateError.unsupportedSchemaVersion(1)`. The schema version becomes 2 (`currentSchemaVersion` is `migrations.count + 1`, `:16`).
- A v1 file is therefore undecodable. The Engine sets it aside as `state.json.bad` (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:20-23`) and koko runs a first launch: every window joins Workspace 1, as on a first install. `settings.json` (hotkeys, border, inset, your templates) is a separate file and is not touched.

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

**Status:** resolved

**Notes:**

- The 56 reads of `desk.active`, `desk.previous` and `activeWorkspace` in 24 source files on main at 9320820 change, and so do the 31 `Desk(` calls in the core tests and the desk reads in four Engine test files (`EngineEffectsTests`, `EngineDispatchTests`, `EngineMenuTests`, `EngineHotkeyTests`). All of these changes are mechanical. Keep this diff free of behaviour changes, so that no failure can pass for an intended change.
- Existing codec tests whose premise is the schema number change in form, not in meaning. Each is recorded in the Comments:
  - `a schema version other than the current one, with no migration to it, is undecodable` (`RuntimeStateCodecTests.swift:222`, arguments `[0, 2, 99]`): 2 is now the current version, so it becomes `[0, 1, 3, 99]` (1 is refused by the v1 → v2 step).
  - `an older file goes through each migration step in order` (`:260`) and `a file at a later version goes only through the steps after it` (`:276`) encode the current state and inject their own migrations. They set `schemaVersion` to 1 and 2 explicitly.
  - `a missing optional field decodes to its default` (`:206`) removes `desk.previous`, which now decodes as an empty map.
  - `RuntimeStateCodecTests.swift:91` expects `schemaVersion == 1`: it expects `RuntimeStateCodec.currentSchemaVersion`. `:147` expects `desk["active"] == 1`: it checks `desk["shown"][<main key>] == 1`.
  - `EngineRuntimeStateTests.newerSchemaVersion` (`:93-97`) replaces `"schemaVersion" : 1` with 2. Once the current version is 2 that replacement matches nothing, the bytes decode, and the set-aside test fails at `file.badContents == bytes`. It builds its replacement from `RuntimeStateCodec.currentSchemaVersion` (current → current + 1), so later schema steps never break it.
- `KokoCommandTests.swift:44-46` keeps `{"schemaVersion": 1}` undecodable: the v1 → v2 step throws. Its assertions do not change.
- `HotkeyService.swift:83` reads only `desk.view`, so it does not change. The plan listed it, but nothing in it reads the active workspace.
- `LiveDisplayProvider.swift:28-30` already subtracts `barTopInset` from every visibleFrame. The fixtures use the visibleFrames without an inset (inset 0).
- The MacBook's visibleFrame in B and the AW2724HF's when the lid is closed were never measured. Issue 03 adds visibleFrame to `probe.swift`, and the owner reads both in Issue 03's manual check. Use the menu bar alone: (242,1113,1470,923) and (0,30,1920,1050). Correct them in Issue 04.
- Rolling back: an MVP 02 build cannot read schema 2 either. It sets the file aside as `state.json.bad` and starts from zero, as this Issue does for a v1 file. There is no backup, by owner decision. The spec says so.
- Multiple displays: no behaviour change. Only the main display has a desk entry, and windows on another display stay untracked, as in MVP 02. Core-tested. The smoke suite runs in arrangement A only.

- [x] Test first (SW-20), failing on main: `RuntimeStateCodecTests` shows that a v1 file (an encoded MVP 02 state with `schemaVersion` 1) is undecodable with `unsupportedSchemaVersion(1)`, and that a v2 state round-trips with `shown`, `previous` and `returning` keyed by `uuid#index`.
- [x] Test first: `EngineRuntimeStateTests` shows that a v1 `state.json` is set aside as `state.json.bad` and that the launch then runs a first launch (every window joins Workspace 1, `shown[main]` is Workspace 1).
- [x] Test first: on fixtures A, B and lid closed, a lid close, a lid open, A to B and B to A keep the same workspace in `shown[main]`. After each, `shown` has one key, the new main display's, `activeWorkspace` is unchanged, invariant 1 holds, and the effects equal literal arrays the builder captured on main at f63ce5a (the Comments name the commit). A relaunch from the state saved after a lid close resumes every workspace instead of running a first launch.
- [x] Test first: a first launch whose observation has no main display creates Workspace 1 and leaves `shown` empty, and the next events are handled. A following observation on `Fixtures.mainDisplay` gives the MVP 02 result, with Workspace 1 in `shown[main]`.
- [x] Test first: codec tests cover v2 files whose view is `normal`, `building` and `showingAll`, and a v2 file with no `previous` or `returning` (each decodes to an empty map).
- [x] Test first: `InvariantTests` has "the checker reports" tests for invariant 1 in its per-display form (a `shown` key that is not the main display, and a value of `shown`, `previous` or `returning` naming a missing workspace) and for two displays showing the same workspace, where the checker reports the new invariant, and invariant 1 for the extra key.
- [x] `KokoCommandTests` still treats `{"schemaVersion": 1}` and `{"schemaVersion": 99}` as undecodable, with the same assertions. `EngineRuntimeStateTests.newerSchemaVersion` builds its replacement from `RuntimeStateCodec.currentSchemaVersion`.
- [x] The `BarSnapshotTests` and `ReadModelTests` golden JSON is unchanged byte for byte. The three random-sequence seeds (`RandomSequenceTests.swift:6`) keep their guard counters, and the Comments record that a per-step event log of seeds 1, 42 and 20_261_117 is identical on main and on the branch, with the command used.
- [x] `Tests/KokoPlatformTests/Support/OwnerDisplays.swift` defines arrangements A, B and lid closed with the same frames and visibleFrames as `Tests/KokoCoreTests/Support/Fixtures.swift`.
- [x] `docs/spec/persistence-and-recovery.md` states schema 2 and that a v1 file is set aside as `state.json.bad` with a first launch, by owner decision (today `:123` and `:213` say version 1 with no steps). Its list of what is saved (`:11`) says the desk is `shown`, `previous` and `returning`, keyed by display id, plus the view. It states that an MVP 02 build also sets a v2 file aside and starts from zero.
- [ ] Manual check after install (agent or owner, arrangement A; recorded in Comments): install the branch over the owner's MVP 02 `state.json`. The old file is in `state.json.bad`, koko starts from zero (every open window in Workspace 1), `settings.json` is unchanged, and `command koko state` succeeds. `scripts/smoke.sh` setup, desk_check, parking, zones, prompts and race pass.
- [x] The typecheck check and the full suite pass, with no existing assertion weakened.

## Comments

- 2026-11-22, branch `issue/02-the-desk-is-kept-per-display`, build step:
  - The literal effect arrays in `OwnerDisplayChangeTests` were captured on main at 039c28d, whose `Sources/` and `Tests/` equal f63ce5a (`git diff --stat f63ce5a 039c28d -- Sources Tests` is empty), with a throwaway test that printed the effects of each change.
  - Codec tests changed in form only: `a schema version other than the current one…` takes `[0, 1, 3, 99]`; `an older file goes through each migration step…` sets `schemaVersion` 1 (the later-version test already sets 2); `a missing optional field decodes to its default` expects `desk.previous == [:]`; the JSON test expects `RuntimeStateCodec.currentSchemaVersion`; the ids test reads `desk["shown"][<main key>] == 1`. `EngineRuntimeStateTests.newerSchemaVersion` replaces current with current + 1.
  - Event log of seeds 1, 42 and 20_261_117: a throwaway `Tests/KokoCoreTests/EventLogTests.swift` ran the `RandomEvents` sequence for 8,000 steps per seed (the longest `RandomSequenceTests` run; the shorter ones are prefixes) plus the 1,000 `nextLaunched()` first launches, logging each event (a relaunch logged without its persisted state), its effects, the workspace shown on the main display, its previous, the view, the workspace ids, the window count and the invariant violations. Command: `EVENT_LOG_DIR=<dir> scripts/test-file.sh Tests/KokoCoreTests/EventLogTests.swift`, on main and on the branch, compared with `Set([...])` contents sorted (their print order varies per process). Events, effects and every other field are identical for all three seeds. The only difference is the shown workspace between a first launch with no display and the next observation with one (seed 1 steps 1214-1218, 4395, 5435; seed 20_261_117 step 803): main reports Workspace 1, the branch nil, as the Issue asks; no hotkey or switch that depends on it falls in those steps. The guard counters pass (`RandomSequenceTests` passes).
- 2026-11-22, branch `issue/02-the-desk-is-kept-per-display`, deliver step:
  - The desk is kept per display (schema 2: `shown`, `previous`, `returning` keyed by display id); a v1 `state.json` is set aside as `state.json.bad` and koko starts from zero. Review fixes: `OwnerDisplayChangeTests` also asserts `previous` moves to the new main display's key; `BarSnapshot`, `ReadModel` comments and `docs/spec/bar-bridge.md` say `active` is null while no main display is known.
  - Tests: full suite at 624eda3, `swift test` passed, 464 tests in 55 suites, exit 0. Typecheck and lint exit 0.
  - Reviews: round 1 APPROVED (review.md), round 2 APPROVED (review-2.md). The manual install check and `scripts/smoke.sh` remain open for the owner.
