# 03: Every connected display shows a workspace

**What to build:** After Issue 02 the desk has an entry only for the main display. In this Issue every connected display gets one. The external display shows a workspace of its own, but its windows stay untracked, so that workspace is always empty and nothing moves on screen. Line numbers below are from main at 9320820; Issue 02 moves some of them.

The assignment rule is a pure core function. Each connected display without a `shown` entry, taken in the order of `displays` (main first), gets:
1. its `returning` workspace, if that workspace is hidden (not a value of `shown`) and has no members;
2. else the lowest-numbered hidden workspace with no members (unnumbered ones last, then in creation order);
3. else a new empty workspace. It takes the lowest free number and the name "Workspace n", as ⌃⌥⌘N does. If 1...9 are all taken, it is unnumbered and named from "Workspace 10" up, reachable from the menu. Share the minting with `newWorkspace` (`WorkspaceState+Switch.swift:48-57`, `mintDefaultArrangement` at `:95-103`, `newWorkspaceName` at `:107-112`).

A `returning` entry is removed once its display has a `shown` entry again.

Where the rule runs:
- At first launch, right after Workspace 1 is set up (`WorkspaceState+Handle.swift:90-95`). With fixture A, Workspace 1 shows on the MacBook with its windows and a new, empty Workspace 2 shows on the AW2724HF.
- At every observation, right after the displays are taken (`WorkspaceState+Observed.swift:71-76`). That also covers relaunch, which runs `observe` (`WorkspaceState+Relaunch.swift:50`).
- It cannot live in `adoptDisplays` alone. After the Issue 02 migration the display set is unchanged, so `hasSameDisplays` (`WorkspaceState+Observed.swift:164-169`) is true and `adoptDisplays` (`:75`) never runs.

Interim display-change rule, in `adoptDisplays` (`WorkspaceState+DisplayChange.swift:20-115`), until Issue 06:
- It keeps Issue 02's re-key of the main display's entry: the main display keeps showing the same workspace across a lid close, a lid open and a main-display change (A to B), as today. The new main display's own entry, if it had one, is dropped first, so its workspace becomes hidden.
- A gone display that was not the main display moves its `shown` entry to `returning`. A gone main display leaves no `returning` entry: its workspace moved to the new main.
- Any other connected display keeps its entry, unless that entry names the main display's workspace. In that case the entry is dropped, and the assignment rule fills it.
- No membership changes. The desk re-assert still acts on the main display only (`reassertDeskOnNewDisplays`, `:124-152`).

A temporary invariant checks that a workspace shown on a non-main display has no members. Issue 04 removes it. Invariant 1 (Issue 02) widens: after launch, `shown` has exactly one key per connected display and no other key.

Rules that keep the external's workspace empty:
- Switching to a workspace shown on a non-main display moves no window. It behaves like a switch to the workspace already shown on main: the guard sits after `desk.view = .normal` and `namePrompt = nil` (`WorkspaceState+Switch.swift:24-25`), so show all, build mode and the name prompt still end, and the main display is re-asserted, as any switch does. The focus effect is `.activateKoko`. Outside show all, build mode and the prompt it changes no state. This lives in `switchDesk` (`WorkspaceState+Switch.swift:22-30`), so it covers ⌃⌥⌘ + digit, ⌃⌥⌘B (`:35-38`), a menu row and `koko://switch`.
- Sending to it (`sendFrontWindow`, `WorkspaceState+Send.swift:32-35`) changes nothing. The only effect is `.announce("Workspace n is on another display")`.
- Delete is refused while `workspaces.count <= displays.count`. That covers `deleteDestination` (`WorkspaceState+Delete.swift:8-15`, which feeds the menu rows at `StatusMenuModel.swift:186`), the Delete submenu (`StatusMenuModel.swift:188`) and the build-mode panel's `canDelete` (`BuildModePanelModel.swift:37`). With one display this is today's `count > 1`.
- Deleting the workspace shown on the main display switches to `previous[main]` if it is hidden, else to the lowest-numbered hidden workspace. It never switches to a workspace shown on another display (`:12-14` today takes any other workspace).
- Deleting a workspace shown on a non-main display is refused: `deleteDestination` returns nil for it, so its menu row, its Delete submenu entry and the panel's `canDelete` are disabled. Without this, `shown[AW]` would name a removed workspace until the next observation, and from Issue 04 its members would join the main display's workspace while they stay on the AW. Issue 08 lifts this refusal.
- Deleting any workspace clears every `previous` and `returning` entry that names it (today only `desk.previous`, `WorkspaceState+Delete.swift:47` and `:50`).
- New workspace (⌃⌥⌘N), build mode and show all stay on the main display. `newWorkspace` and `cancelNewWorkspace` change only `shown[main]`, `previous[main]` and `view`. Today they replace the whole Desk (`WorkspaceState+Switch.swift:58` and `:87`), which would drop `shown[AW]` and `returning`.

Tooling:
- `scripts/smoke/probe.swift:7-11` prints each screen's visibleFrame too.
- `scripts/smoke/kk.py` gains `screens()`.
- New `scripts/smoke/unplug.py`, human-driven. It prints what to do and waits for the screen count to change. Before and after, it asserts desk_check, "no tracked window lost" and "every parked window shows on no display". Then it scans `/usr/bin/log show --predicate 'subsystem == "dev.diegorv.koko-spaces"' --last 5m` for `effect not carried out`, and tolerates only the known Calculator restore line (MVP 02 Issue 03 Comments, `.scratch/mvp-02-daily-polish/issues/03-a-failed-move-says-which-window-and-effect.md:22`). A `--lid` variant waits for the MacBook to disappear, so that the AW2724HF becomes main.
- `scripts/smoke.sh` takes exactly one argument today (`:24`) and prints its usage from lines 6-14 (`sed -n '6,14p'`, `:25`). It must pass `--lid` through, list `unplug`, and widen that `sed` range to the new usage lines.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke.sh, scripts/smoke/probe.swift, scripts/smoke/kk.py, scripts/smoke/unplug.py, docs/spec/displays.md, docs/spec/workspaces.md, docs/spec/switching-and-show-all.md, docs/spec/send-and-hotkeys.md, docs/spec/eligibility-and-first-launch.md, docs/adr/0010-a-workspace-per-display.md

**Blocked by:** 02

**Status:** ready-for-agent

**Notes:**

- Owner questions 1 and 4 apply (`docs/decisions/mvp-03-scope.md`, "Owner answers, 2026-11-21"). The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- On the owner's Mac, the first launch after this Issue gives the AW2724HF an existing workspace only if one is hidden and empty. Otherwise koko creates a new one, for example "Workspace 4". It shows up in the status menu, unchecked, and in the bar snapshot's `workspaces`, so sketchybar shows one more pill. `active` stays the main display's workspace.
- Existing tests that use `Fixtures.sideDisplay` will now also see the side display's workspace: `DisplayChangeTests`, `DropTests`, `RescueTests`, `ZoneOverlayModelTests`, `ObservedTests`, `InvariantTests`, `FirstLaunchTests` (`:74`), `RuntimeStateCodecTests` (`:7`, check only) and the Engine's `EngineRandomSequenceTests` through `Tests/KokoPlatformTests/Support/RandomEngineRun.swift:57` (`isMain: false`, check only). Update only their expected workspace lists and keep every other assertion. The Issue's Comments name each test changed this way.
- In the random tests, draw any new choice this Issue adds from a third `SplitMix64` (beside `generator` and `hotkeys`, `Tests/KokoCoreTests/Support/RandomEvents.swift:44-47`). The existing seeds then keep drawing the same events.
- The spec must state the interim behaviours. Switching to the external's workspace only gives koko the keyboard. Sending to it is refused with a HUD, and deleting it is refused. A display change keeps today's main-display rule, and the external's workspace hides when the external goes away. Issues 06, 07 and 08 replace these.
- Multiple displays: the external display gets a workspace, but its windows stay untracked and nothing moves on it. Lid close and main-display changes behave as in MVP 02 for the main display. Core-tested on fixtures A, B and lid closed. Unplug and replug of the AW2724HF are smoke-checked by the owner. The lid is not checked by hand in this Issue.

- [ ] Test first (SW-20): a relaunch test loads a migrated state with one desk entry, with both displays connected and the same display set as stored. At the first observation the AW2724HF gets an entry, and no effect moves a window.
- [ ] Test first: a first launch with fixture A shows Workspace 1 on the MacBook with its windows and an empty Workspace 2 on the AW2724HF.
- [ ] Test first: the assignment rule picks the returning workspace when it is hidden and empty. Otherwise it picks the lowest-numbered empty hidden workspace. Otherwise it mints the lowest free number, and an unnumbered workspace when 1...9 are taken.
- [ ] Test first: the interim rule on fixtures A, B and lid closed. The main display keeps showing its workspace across lid close, lid open and A to B. A gone non-main display's entry is in `returning`; a lid close leaves no `returning` entry for the MacBook. No tracked window changes workspace.
- [ ] Test first: switching (number, ⌃⌥⌘B and menu row) to the workspace shown on the AW2724HF yields only `.activateKoko` and leaves the state unchanged. With view `.showingAll`, the same switch ends show all with the effects of a switch to the main display's own workspace, then `.activateKoko`. Sending to it yields only the announcement.
- [ ] Test first: Delete is refused at `workspaces.count == displays.count`, with the menu row and submenu disabled and the panel's `canDelete` false. Deleting the workspace shown on the AW2724HF is refused. Deleting the main display's workspace never switches to the workspace shown on the AW2724HF. Deleting any workspace clears every `previous` and `returning` entry that names it, and the invariants hold.
- [ ] Test first: on fixture A, ⌃⌥⌘N then Cancel, ⌃⌥⌘N then a name, show all, build mode and Rename… keep the AW's `shown`, `previous` and `returning` entries unchanged.
- [ ] Test first: `InvariantTests` has "the checker reports" tests for a connected display without an entry and for a member in a workspace shown on a non-main display (the temporary invariant).
- [ ] `RandomSequenceTests` gets a guard counter that fails if no run ever gives a second display a workspace. The existing guard counters still pass for all three seeds.
- [ ] With `probe` extended, the owner reads the visibleFrames in arrangement B and with the lid closed. The Issue 02 estimates in `Tests/KokoCoreTests/Support/Fixtures.swift` and `Tests/KokoPlatformTests/Support/OwnerDisplays.swift` are corrected, or the Comments say why they stay.
- [ ] Manual check after install (owner, both displays connected, arrangement A; recorded in Comments): nothing moves on screen, the status menu lists the AW2724HF's workspace, and `scripts/smoke.sh desk_check` passes. `scripts/smoke.sh unplug` passes for one unplug and replug of the AW2724HF. The existing smoke suite still passes.
- [ ] The typecheck check and the full suite pass.

## Comments
