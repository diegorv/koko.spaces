# 09: Status menu, bar snapshot and koko state show every display

**What to build:** The three surfaces that describe the desk say what every display shows. Line numbers below are from main at 9320820; Issues 02-07 move them.

StatusMenuModel (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift`):
- The label (lines 149-152) lists the shown workspaces, main display first, then the others by frame (x, then y), joined by " | ": "1 Dev | 2 Ai" (owner question 7). `labelLimit` (line 114, 12 characters, the notch budget) counts the whole joined label, not each part. When the label is longer, each part becomes its number: "1 Code | 2 Mail" (15 characters) shows as "1 | 2", and so do the default names "Workspace n". With one display the label is unchanged: the name alone, shortened past `labelLimit`. During show all it is "All windows" (line 106).
- Every workspace shown on some display is checked (line 175 compares with `desk.active` today).
- Update the doc comments that say "the active workspace" in `Sources/KokoSpaces/StatusMenuLabel.swift:6` and `Sources/KokoSpaces/StatusMenu.swift:13`. Neither file's code changes: the label is a plain `Text(model.label)` and the checkmark reads `row.isChecked`.
- Rename… acts on the workspace shown on the target display (`Engine.openRename()`, `Sources/KokoPlatform/Engine/Engine+Rename.swift:7-12`, which reads `desk.active` on line 8 today). The rows' switch (`.switchTo`, line 83) already acts on the target display from Issue 07; this Issue only pins it.
- Arrange this workspace (`.setBuildMode(true)`, line 85) stays on the main display until Issue 12.

BarSnapshot (`Sources/KokoCore/BarSnapshot/BarSnapshot.swift`):
- Keeps `protocolVersion` 1 (line 49), `ready` (true once launched, line 67) and `active` (the workspace shown on the main display, line 68).
- Adds `displays: [{id, frame, isMain, active}]`: `id` is the DisplayID key `uuid#index` (`Sources/KokoCore/Displays/DisplayID.swift:14`), `frame` is the display's frame in the core's top-left space, `active` is the id of the workspace it shows. The order is stable: main first, then by frame (x, then y). The array is empty before launch.
- The hand-written encoder (lines 80-87) encodes `displays` too. Equal desks still encode to the same bytes, and the Engine still skips a write when the snapshot equals the last one (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:99`).

Read model (`Sources/KokoCore/ReadModel/ReadModel.swift`):
- `currentSchemaVersion` becomes 2 (line 75).
- `displays: [{id, isMain, frame, visibleFrame, activeWorkspace}]`, in the same order as the snapshot's, replaces the top-level `activeWorkspace` (lines 78-80, 91, 126).
- Each window gets `display` (its `TrackedWindow.display` key). Each zone gets `display`, the key of the display whose layout it comes from (the flatMap over `state.displays`, lines 112-116).
- Every key stays present, with `null` for a missing value.
- The help in `Sources/KokoCore/ReadModel/KokoCommand.swift:14-29` says "the workspace each display shows" in place of "the active workspace". The two lag sentences stay, as KokoCommandTests checks them (lines 81-87).

The Issue's Comments describe the follow-up in the owner's dotfiles repo: the bar reads `displays`, matches each bar to its display by frame, and sends `koko://switch?number=N&display=<uuid>%23<index>`, the id's `#` percent-encoded (Issue 07). docs/spec/bar-bridge.md says so too.

**Files:** Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoSpaces/StatusMenuLabel.swift, Sources/KokoSpaces/StatusMenu.swift, Sources/KokoPlatform/Engine/Engine+Rename.swift, Tests/KokoCoreTests/StatusMenuModelTests.swift, Tests/KokoCoreTests/BarSnapshotTests.swift, Tests/KokoCoreTests/ReadModelTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoPlatformTests/EngineBarSnapshotTests.swift, Tests/KokoPlatformTests/EngineMenuTests.swift, docs/spec/menu-bar-and-login.md, docs/spec/bar-bridge.md, docs/spec/koko-state.md, docs/adr/0010-a-workspace-per-display.md

**Blocked by:** 07

**Status:** ready-for-agent

**Notes:**

- Owner question 7 applies (both workspaces in the label, main first). The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- The label rule for an unnumbered workspace past the budget is not settled: discovery picks one (for example its name shortened to fit) and a test pins it (criterion below).
- Until the dotfiles follow-up, the AW's bar lights the main display's workspace, because it reads `active`. docs/spec/bar-bridge.md states this as known.
- docs/spec/bar-bridge.md says the snapshot "always has the same five top-level keys". The spec changes to six, and says `displays` is additive within protocolVersion 1.
- The additive `displays` field assumes the bar's JSON reader ignores unknown keys. Check the dotfiles reader before merging. If it is strict, keep the field and note it for the dotfiles change. Never change `active`'s meaning: today's bar keeps reading it.
- The read model's schemaVersion moves to 2 because `activeWorkspace` goes away. KokoCommandTests' undecodable `{"schemaVersion": 1}` and `99` cases are about the runtime state file, not the read model, and stay as they are.
- A display change now changes the snapshot (its `displays`), so it writes and posts once more than today. That is intended.
- Multiple displays: these surfaces describe both displays from this Issue. Status after it: core- and Engine-tested on fixture A; the label in both menu bars hand-checked by the owner; the bar's per-display pills wait for the dotfiles follow-up; lid closed and arrangement B core-tested only.

- [ ] Test first (SW-20): StatusMenuModelTests, two displays showing different workspaces: the label lists both, main first ("1 Dev | 2 Ai", exactly 12 characters), falls back to numbers past `labelLimit` ("1 Code | 2 Mail" shows "1 | 2"), and both workspace rows are checked. With one display the label and checkmarks are as before.
- [ ] Test first: StatusMenuModelTests pins the label when a shown workspace is unnumbered and the joined label is past `labelLimit`; the test name states the chosen rule.
- [ ] Test first: BarSnapshotTests golden JSON with two displays: `displays` lists both with id, frame, isMain and active in the stable order; `active` is the main display's workspace; equal desks encode to the same bytes; before launch `displays` is empty and `ready` false.
- [ ] Test first: ReadModelTests golden JSON (schemaVersion 2) built from a two-display fixture whose displays show distinct workspaces, so a single-display projection cannot pass. Windows and zones carry `display`.
- [ ] Test first: EngineBarSnapshotTests: a switch on the AW2724HF writes one snapshot that differs from the last only in the AW's `active`, and posts one notification.
- [ ] Test first: EngineMenuTests: with focus on the AW, a workspace row switches the AW and Rename… opens the prompt for the AW's workspace.
- [ ] KokoCommandTests' help assertions still hold, unweakened.
- [ ] docs/spec/menu-bar-and-login.md, docs/spec/bar-bridge.md and docs/spec/koko-state.md state the new label, snapshot and read-model shapes, each with its multi-display status.
- [ ] Manual check after install (owner, MacBook plus AW2724HF in arrangement A; recorded in Comments): the label and checkmarks are right in both menu bars; both sketchybar bars still work; `koko state` lists both displays with their workspaces.
- [ ] The typecheck check and the full suite pass.

## Comments
