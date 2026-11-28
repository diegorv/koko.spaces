# 08: The core names a display for every workspace read

**What to build:** A refactor with no behaviour change, which prepares Issue 09 (switching acts on the focused display). Every read of "the active workspace" names its display, every switch names the display it acts on, and the core keeps a focused display that nothing reads yet. Line numbers below are from main at 9320820; Issues 02-07 move them.

Workspace reads:
- `activeWorkspace` (`WorkspaceState.swift:57-59`) goes away. In its place come `shownWorkspace(on: DisplayID)` and `targetWorkspace`, the workspace shown on `targetDisplay = focusedDisplay ?? main`, so the compiler flags every call site. On main at 9320820 there are 56 reads of `activeWorkspace`, `desk.active` and `desk.previous` in 24 files. In this Issue every one of them reads `shownWorkspace(on: main)` or the main display's entry; Issue 09 decides which ones move to the target display.
- `switchTo` becomes `switchTo(_:on:)`, and every caller names the display: `Event.switchTo`, `switchToNumber` and `switchToPrevious`, branch 4 of `activate` (`WorkspaceState+Activated.swift:40-48`), `followComebacks` (`WorkspaceState+Observed.swift:225-240`) and `delete` (`WorkspaceState+Delete.swift:45-49`). In this Issue every caller passes main.

The focused display:
- Add the transient `focusedDisplay: DisplayID?` to WorkspaceState, next to `focusedWindow` (`Sources/KokoCore/Workspace/WorkspaceState.swift:25-28`).
- It is set by activating a tracked shown window: branch 1 of `activate` (`WorkspaceState+Activated.swift:30-34`) and the sibling focus of branch 2 (`:35-39`). It takes that window's display.
- It is set by the ⌘Tab bring-in while building, branch 3 (`WorkspaceState+Activated.swift:43-44`, `:99-100`), which sets `focusedWindow` today: it takes the display the window is restored on (main until Issue 14).
- It is set by every pointer `.down`, with or without a window under the cursor (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:10-12`), to the display under the location. PointerService already sends `.down(location:, window: nil)` over the bare desktop (`Sources/KokoPlatform/Pointer/PointerService.swift:171-179`).
- It is set by every switch, to the display that switched.
- koko's own activation and untracked windows leave it alone (`WorkspaceState+Activated.swift:22-29` clears only `focusedWindow`). koko's own activation (`.activateKoko`, Issue 20 of MVP 02) arrives as an activation of an app with no tracked window, and it must keep `focusedDisplay`, or from Issue 09 every switch to an empty workspace would send the next hotkey to the main display.
- It resets at relaunch, with the other transient fields (`WorkspaceState+Relaunch.swift:28-33`), and is cleared when its display goes away.
- It is never saved. A stored property left out of `CodingKeys` (`WorkspaceState.swift:65-69`) is not encoded. `RuntimeStateChange.persistedPart` (`Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:22-28`) blanks it, so a change of `focusedDisplay` alone writes no state.json.
- Nothing reads `focusedDisplay` or `targetWorkspace` in this Issue.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/Drag/, Sources/KokoCore/RuntimeState/RuntimeStateChange.swift, Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift, Sources/KokoCore/NamePrompt/NamePromptModel.swift, Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoPlatform/Engine/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/persistence-and-recovery.md

**Blocked by:** 07

**Status:** resolved

**Notes:**

- Keep this diff free of behaviour changes, as Issue 02 did, so that no failure can pass for an intended change. The mechanical renames are kept apart from Issue 09's behaviour.
- No new random draws. The three seeds draw the same events as on main, and the guard counters are unchanged.
- docs/spec/persistence-and-recovery.md states that `focusedDisplay` is not saved and that a change to it alone writes nothing.
- Multiple displays: no behaviour change. `focusedDisplay` is kept but not read. Core-tested on fixture A.

- [x] Test first (SW-20): on fixture A, a pointer `.down` over the AW's bare desktop (window nil) sets `focusedDisplay` to the AW, and koko's own activation afterwards does not clear it. Activating a tracked shown window on the AW sets it to the AW, the ⌘Tab bring-in while building sets it to the display the window is restored on, and a switch sets it to the display that switched.
- [x] Test first: unplugging the focused display sets `focusedDisplay` to nil, and a relaunch starts with it nil.
- [x] Test first: a RuntimeStateChange test shows that a change of `focusedDisplay` alone does not write state.json.
- [x] `activeWorkspace` is gone. Every former call site reads `shownWorkspace(on: main)` or the main display's entry, and `switchTo(_:on:)` replaces `switchTo`, with every caller passing main.
- [x] The Comments list every reviewed `activeWorkspace`, `desk.active` and `desk.previous` call site and what it now reads.
- [x] No behaviour change: existing tests change only by these renames, with no assertion changed except one (owner, 2026-11-22): DragTrackerTests "a click without a move changes nothing" and DropTests "a free drop that leaves the window's centre off the main display records nothing" compare `state` with `before` whose `focusedDisplay` is the main display, since their click now sets it; the `BarSnapshotTests` and `ReadModelTests` golden JSON is unchanged, and the three random-sequence seeds keep their guard counters.
- [x] docs/spec/persistence-and-recovery.md states that `focusedDisplay` is not saved and that a change to it alone writes nothing.
- [x] Manual check after install (owner, arrangement A; recorded in Comments): the existing smoke suite (setup, desk_check, parking, zones, prompts, race) passes.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/08-the-core-names-a-display-for-every-workspace-read`, build step:
  - On main at 7e88c53 the reads were already named `activeWorkspace` (a `Workspace?`), `shownOnMainDisplay` (the former `desk.active`) and `previousOnMainDisplay` (the former `desk.previous`), since Issue 02 keyed the desk by display. All three are gone. ID reads now read the main display's entry, `desk.shown[main]` / `desk.previous[main]`; `Workspace` reads read `shownWorkspace(on: main)`. Each site takes `main` from `mainDisplay` as the helpers did, so no main display still reads nil. Reviewed call sites in `Sources/` (line numbers on the branch):
    - `BarSnapshot/BarSnapshot.swift:69` `active`: `shownOnMainDisplay` → `mainDisplay.flatMap { desk.shown[$0.id] }`.
    - `BuildMode/BuildModePanelModel.swift:28-29`: `activeWorkspace` → `shownWorkspace(on: main.id)`.
    - `DeleteConfirmation/DeleteConfirmationModel.swift:22`: `shownOnMainDisplay` → `mainDisplay.flatMap { desk.shown[$0.id] }`; `:27`: `shownOnMainDisplay` → `active` (the value just set at `:22`); `:36`: `shownOnMainDisplay` → the main display's entry.
    - `Drag/FocusBorderModel.swift:18`: `activeWorkspace` → `shownWorkspace(on: main.id)`.
    - `Drag/WorkspaceState+Pointer.swift:174` (free-drop zone layout): `activeWorkspace` → `shownWorkspace(on: main.id)`.
    - `NamePrompt/NamePromptModel.swift:47`, `:49`: `shownOnMainDisplay` → the main display's entry.
    - `ReadModel/ReadModel.swift:92`: `shownOnMainDisplay` → the main display's entry. The read model's own `activeWorkspace` field and JSON key stay (golden JSON unchanged).
    - `StatusMenu/StatusMenuModel.swift:152` title: `activeWorkspace` → `shownWorkspace(on: main)`; `:178` check mark: `shownOnMainDisplay` → `desk.shown[main]`.
    - `Workspace/WorkspaceState+Activated.swift:70` (sibling focus): `activeWorkspace` → `shownWorkspace(on: main.id)`; `:92` (⌘Tab bring-in): `shownOnMainDisplay` → `desk.shown[main.id]`.
    - `Workspace/WorkspaceState+BuildMode.swift:11`: `activeWorkspace` → `shownWorkspace(on: main.id)`; `:43`: `shownOnMainDisplay` → `desk.shown[main.id]`.
    - `Workspace/WorkspaceState+Cycle.swift:11`: `shownOnMainDisplay` → `desk.shown[main.id]`.
    - `Workspace/WorkspaceState+Delete.swift:11`: `shownOnMainDisplay` → `desk.shown[main]`; `:16`, `:18`: `previousOnMainDisplay` → `desk.previous[main]`.
    - `Workspace/WorkspaceState+Handle.swift:14` (first launch or relaunch): `persisted.activeWorkspace` → `persisted.shownWorkspace(on: main.id)` with `main` the persisted main display.
    - `Workspace/WorkspaceState+Send.swift:30`: `shownOnMainDisplay` → `desk.shown[main.id]`.
    - `Workspace/WorkspaceState+Switch.swift:47` (`switchToPrevious(on:)`): `previousOnMainDisplay` → `desk.previous[display]`; `:97` (cancel new workspace): `previousOnMainDisplay` → `mainDisplay.flatMap { desk.previous[$0.id] }`; `:275`: `shownOnMainDisplay` → `desk.shown[main.id]`.
    - `KokoPlatform/Engine/Engine+Rename.swift:8`: `shownOnMainDisplay` → `desk.shown[main.id]`.
  - `switchTo(_:on:)`, `switchDesk(to:on:)`, `switchToPrevious(on:)` and `switchTo(number:on:)` name the display. Every caller passes main: `Event.switchTo`, `.switchToNumber`, `.switchToPrevious` (`+Handle.swift:49-54`), branch 4 of `activate` (`+Activated.swift:51`), `followComebacks` (`+Observed.swift:271`) and `delete` (`+Delete.swift:53`).
  - Tests: 28 test files read the three helpers on main; each now reads the fixture's main display entry or `shownWorkspace(on:)` of it, and the random tests (whose main display changes) read `mainDisplay.flatMap { desk.shown[$0.id] }`. `RandomEvents` makes no new draws. The only assertion changes are the two the owner allowed: `DragTrackerTests` "a click without a move changes nothing" and `DropTests` "a free drop that leaves the window's centre off the main display records nothing" compare with `before` whose `focusedDisplay` is the main display.
  - Defaults taken: a mouse-down on no display leaves `focusedDisplay`; "every switch" is every `switchDesk` past its guard, including one to the shown workspace; `newWorkspace` and cancelling it leave `focusedDisplay`.

- 2026-11-22, branch `issue/08-the-core-names-a-display-for-every-workspace-read`, deliver: the core reads `shownWorkspace(on:)` / the main display's entry everywhere, `switchTo(_:on:)` names the display, and `focusedDisplay` (not saved) tracks pointer, activation and switches. Tests: `swift build --build-tests`, `scripts/lint.sh` and `scripts/test-file.sh Tests/KokoCoreTests/SwitchTests.swift` (16 tests) exit 0; full suite `swift test` on 6265861 exit=0, 228 tests in 36 suites and 549 tests in 61 suites passed. Reviews: round 1 APPROVED (review.md), round 2 APPROVED (review-2.md, one nit left for Issue 09). Open: the owner's manual smoke suite on arrangement A is not yet recorded.

- Hand check, 2026-11-22, by the agent on the owner's Mac (MacBook Air M4 main, AW2724HF above at (-242,-1080), arrangement A), installed from main at f4eebd5 (Issues 01-08): `scripts/smoke.sh` setup, desk_check, parking (six arrangements, B included), zones (Halves on workspace 1), prompts, race and displays (arrangements A and B) all passed. A first `prompts` run after `displays` failed because `displays` left its TextEdit windows open (TextEdit refuses `every document whose text is`); fixed in 53ae9f8, after which displays then prompts passed. The smoke suite listed in the criterion passed.
