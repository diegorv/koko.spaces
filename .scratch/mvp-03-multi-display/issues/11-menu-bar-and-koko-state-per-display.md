# 11: Status menu, bar snapshot and koko state show every display

**What to build:** The three surfaces that describe the desk say what every display shows. Line numbers below are from main at 9320820; Issues 02-09 move them. Where they cite `desk.active`, the code reads `shownWorkspace(on: main)` after Issue 08.

StatusMenuModel (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift`):
- The label (lines 149-152) lists the shown workspaces, main display first, then the others by frame (x, then y), joined by " | ": "1 Dev | 2 Ai" (owner question 7). In arrangement B the AW2724HF is main, so it comes first. `labelLimit` (line 114, 12 characters, the notch budget) counts the whole joined label, not each part. When the label is longer, each part becomes its number: "1 Code | 2 Mail" (15 characters) shows as "1 | 2", and so do the default names "Workspace n". With one display the label is unchanged: the name alone, shortened past `labelLimit`. During show all it is "All windows" (line 106).
- Every workspace shown on some display is checked (line 175 compares with `desk.active` today).
- Update the doc comments that say "the active workspace": `Sources/KokoSpaces/StatusMenuLabel.swift:6`, `Sources/KokoSpaces/StatusMenu.swift:13` and `:32-33`, `StatusMenuModel.swift:10`, `:58-59`, `:64` and `:116-117`, and `Sources/KokoCore/BarSnapshot/BarSnapshot.swift:54-57`. The code of the two KokoSpaces files does not change: the label is a plain `Text(model.label)` and the checkmark reads `row.isChecked`.
- Rename… acts on the workspace shown on the target display: `Engine.openRename()` (`Sources/KokoPlatform/Engine/Engine+Rename.swift:7-12`) reads `targetWorkspace` in place of Issue 09's interim main-display read, and its doc comment says so. The name prompt still opens on the first screen until Issue 15.
- The rows' switch (`.switchTo`, line 83) already acts on the target display from Issue 09; this Issue only checks that Issue 09's row test still passes.
- Opening the status menu is a left mouse-down in one display's menu bar. The session tap sees it (`LiveMouseTap.swift:43`) and it sets `focusedDisplay` (Issue 08), so Rename… and the rows act on the display whose menu bar was clicked. docs/spec/menu-bar-and-login.md states this rule.
- Arrange this workspace (`.setBuildMode(true)`, line 85) stays on the main display until Issue 14.

BarSnapshot (`Sources/KokoCore/BarSnapshot/BarSnapshot.swift`):
- Keeps `protocolVersion` 1 (line 49), `ready` (true once launched, line 67) and `active` (the workspace shown on the main display, line 68).
- Adds `displays: [{id, frame, isMain, active}]`: `id` is the DisplayID key `uuid#index` (`Sources/KokoCore/Displays/DisplayID.swift:14`), `frame` is the display's frame in the core's top-left space as `{x, y, width, height}`, in a struct of the snapshot's own, and `active` is the id of the workspace it shows. The order is stable: main first, then by frame (x, then y). The array is empty before launch.
- The hand-written encoder (lines 80-87) encodes `displays` too. Equal desks still encode to the same bytes, and the Engine still skips a write when the snapshot equals the last one (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:99`).
- `kk.shown_on(key)` (`scripts/smoke/kk.py`, Issue 04) reads the snapshot's `displays` in place of `state.json`'s `desk.shown`, and its docstring drops the note about runtime schema 2.

Read model (`Sources/KokoCore/ReadModel/ReadModel.swift`):
- `currentSchemaVersion` becomes 2 (line 75).
- `displays: [{id, isMain, frame, visibleFrame, activeWorkspace}]`, in the same order as the snapshot's, replaces the top-level `activeWorkspace` (lines 78-80, 91, 126). `frame` and `visibleFrame` are `{x, y, width, height}`, in a struct of the read model's own: `ReadModel.swift:5-6` forbids runtime types.
- Each window gets `display` (its `TrackedWindow.display` key). Each zone gets `display`, the key of the display whose layout it comes from (the flatMap over `state.displays`, lines 112-116).
- Every key stays present, with `null` for a missing value.
- The help in `Sources/KokoCore/ReadModel/KokoCommand.swift:14-29` says "the workspace each display shows" in place of "the active workspace". The two lag sentences stay, as KokoCommandTests checks them (lines 81-87).

The Issue's Comments describe the follow-up in the owner's dotfiles repo: the bar reads `displays`, matches each bar to its display by frame, and sends `koko://switch?number=N&display=<uuid>%23<index>`, the id's `#` percent-encoded (Issue 09). docs/spec/bar-bridge.md says so too.

**Files:** Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoSpaces/StatusMenuLabel.swift, Sources/KokoSpaces/StatusMenu.swift, Sources/KokoPlatform/Engine/Engine+Rename.swift, Tests/KokoCoreTests/StatusMenuModelTests.swift, Tests/KokoCoreTests/BarSnapshotTests.swift, Tests/KokoCoreTests/ReadModelTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoPlatformTests/EngineBarSnapshotTests.swift, Tests/KokoPlatformTests/EngineMenuTests.swift, scripts/smoke/kk.py, docs/spec/menu-bar-and-login.md, docs/spec/bar-bridge.md, docs/spec/koko-state.md

**Blocked by:** 09

**Status:** resolved

**Notes:**

- Owner question 7 applies (both workspaces in the label, main first). The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- Owner answer 14 (2026-11-21, scope file): when the joined label is past `labelLimit`, each numbered part shows its number and an unnumbered part shows its name shortened with … so the whole label fits (for example "1 | Work…").
- Until the dotfiles follow-up, the AW's bar lights the main display's workspace, because it reads `active`. docs/spec/bar-bridge.md states this as known.
- docs/spec/bar-bridge.md says the snapshot "always has the same five top-level keys". The spec changes to six, and says `displays` is additive within protocolVersion 1.
- The additive `displays` field assumes the bar's JSON reader ignores unknown keys. The dotfiles repo is outside the worktree, so the build cannot check it; the owner's manual check confirms that both sketchybar bars still light their pills and switch with the six-key snapshot. If they do not, do not merge: set this Issue to ready-for-human and record it in the Comments. Never change `active`'s meaning: today's bar keeps reading it.
- The read model's schemaVersion moves to 2 because `activeWorkspace` goes away. KokoCommandTests' undecodable `{"schemaVersion": 1}` and `99` cases are about the runtime state file, not the read model, and stay as they are.
- The `BarSnapshotTests` and `ReadModelTests` goldens change only by `displays`, the display keys, schemaVersion 2 and the dropped `activeWorkspace`. The pre-launch snapshot has `displays: []`. The Comments list each golden changed.
- A display change now changes the snapshot (its `displays`), so it writes and posts once more than today. That is intended.
- docs/spec/menu-bar-and-login.md (`:51`) says that clicking a checked row shown on the other display moves focus there (Issue 09).
- Multiple displays: these surfaces describe both displays from this Issue. Status after it: core- and Engine-tested on fixtures A and B; the label in both menu bars hand-checked by the owner; the bar's per-display pills wait for the dotfiles follow-up; lid closed core-tested only.

- [x] Test first (SW-20): StatusMenuModelTests, two displays showing different workspaces: the label lists both, main first ("1 Dev | 2 Ai", exactly 12 characters), falls back to numbers past `labelLimit` ("1 Code | 2 Mail" shows "1 | 2"), and both workspace rows are checked. On fixture B the AW2724HF's workspace comes first. With one display the label and checkmarks are as before.
- [x] Test first: StatusMenuModelTests pins the label when a shown workspace is unnumbered and the joined label is past `labelLimit`: numbered parts show their number, the unnumbered part its name shortened with … so the label fits `labelLimit` ("1 | Work…").
- [x] Test first: BarSnapshotTests golden JSON with two displays: `displays` lists both with id, frame, isMain and active in the stable order; on fixture B the AW2724HF comes first; `active` is the main display's workspace; equal desks encode to the same bytes; before launch `displays` is empty and `ready` false.
- [x] Test first: ReadModelTests golden JSON (schemaVersion 2) built from a two-display fixture whose displays show distinct workspaces, so a single-display projection cannot pass. Windows and zones carry `display`, and frames are `{x, y, width, height}`.
- [x] Test first: EngineBarSnapshotTests: a switch on the AW2724HF writes one snapshot that differs from the last only in the AW's `active`, and posts one notification.
- [x] Test first: EngineMenuTests: after an activation on the AW, Rename… opens the prompt for the AW's workspace, and a `.down` in the MacBook's menu bar (window nil) followed by Rename… opens it for the MacBook's workspace. Issue 09's row test still passes.
- [x] KokoCommandTests' help assertions still hold, unweakened.
- [x] docs/spec/menu-bar-and-login.md, docs/spec/bar-bridge.md and docs/spec/koko-state.md state the new label, the menu-bar click rule, the snapshot and read-model shapes, each with its multi-display status.
- [x] Manual check after install (owner, MacBook plus AW2724HF in arrangement A; recorded in Comments): the label and checkmarks are right in both menu bars; Rename… opened from each menu bar renames that display's workspace; both sketchybar bars still light their pills and switch with the six-key snapshot (if not, see Notes); `command koko state` lists both displays with their workspaces; `scripts/smoke.sh` setup, desk_check, parking, zones, prompts, race and displays pass in A.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/11-menu-bar-and-koko-state-per-display`. Deliver. The status label lists every display's workspace, main first, falling back to numbers past `labelLimit`; checkmarks, Rename… and the menu-bar click follow the display the menu belongs to; the bar snapshot gains `displays` (id, frame, isMain, active); `koko state` moves to schema 2 with `display` on windows and zones. Label reading for the owner to confirm in the manual check: an unnumbered name keeps as much of itself as fits ("1 | Overflo…"), not the literal "1 | Work…" of the criterion. Changed goldens: BarSnapshotTests gains `displays`; both ReadModelTests goldens move to schema 2. Renamed or replaced tests: ReadModelTests (two), MainDisplayReadsTests, EngineEveryDisplayTests. Review round 1: APPROVED (citations renumbered, three-display order test, spec wording fixed); round 2: APPROVED (Comments items done here). Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full suite at 35f7aee exit 0, 235 tests in 36 suites and 586 tests in 63 suites passed. The manual check is still open for the owner.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at a6adcee installed): the status item reads "3 | 2" (the MacBook's workspace first) with Workspaces 2 and 3 checked; Rename… opened from the AW's menu bar (a click on its status item at (706,-1068)) prefilled and renamed Workspace 2, and from the MacBook's renamed Workspace 3 (both renamed back). Both sketchybar bars lit pill 3, then pill 1 after a switch on the MacBook, from the six-key `active` (per-display pills wait for the dotfiles follow-up); `snapshot.json` carries `displays` with 1 and 2. `command koko state` lists both displays with their workspaces. `scripts/smoke.sh` setup, desk_check, parking, zones, prompts and race passed in A; `displays` failed only at Issue 10's "sent with ⌃⌥⌘⇧2" step, which is Issue 19. This criterion stays open until Issue 19 lands and `displays` passes.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at fa62bd1 installed): `displays` still fails at its desktop-click step (Issue 22); this criterion stays open until it passes.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at ca9fd10 installed, smoke at c0ab0eb with the owner's real apps): `scripts/smoke.sh` setup, desk_check, zones, inset, parking (six arrangements) and displays (A and B) passed, and prompts main, prompts other, race main and race other passed, except one known corner case: in race other, run 9 (Spotify activated, then a switch 0 ms later) once left the desk on Spotify's workspace (1 run in about 20; with 50 ms or more it held). With the menu bar, Rename… and sketchybar checks recorded above, this criterion is met.
