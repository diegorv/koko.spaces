# 08 - What the unit/integration tests already cover

Read-only skim of Tests/KokoCoreTests (68 files + Support) and Tests/KokoPlatformTests (41 files + Support), about 31k lines. Counts are `@Test` counts from grep, so parametrized tests count once. Test names were sampled, not all read.

## 0. Test layers

- **KokoCoreTests = pure reducer tests.** No file uses FakeWindowSystem. They feed `Event`s (observed, switchToNumber, dropped, ...) to the core and assert the new `WorkspaceState` plus the returned `Effect`s (restore, park, focus, activateKoko). Nothing real runs. All the "frames", "displays" and "windows" are values the test typed in.
- **KokoPlatformTests/Engine*** = the Engine (shell) over fakes: FakeWindowSystem, FakeHotkeyRegistry, FakeMouseTap, FakeScheduler (virtual clock), FakeDisplayProvider, FakeHUD, FakeRuntimeStateFile, FakeBarSnapshotFile, FakeTrustSource, FakeNativeTilingDetector, FakeShiftKey, FakeDeskChangeNotifier, and others. Proves effect ordering, cancellation, trust edges and write ordering.
- **Live\*Tests** = real adapters on a real disk or real OS object (settings file, runtime-state file, Task.sleep scheduler, event tap, notification center, trust source, tiling detector). Thin; no AX window work.
- Support helpers that matter for e2e design:
  - `Core/Support/TwoDisplayDesk.swift`: MacBook plus AW2724HF desk fixture ("arrangement A" and "B").
  - `Core/Support/Fixtures.swift`, `SplitMix64.swift`.
  - `Core/Support/RandomEvents.swift`: random event generator (section 3).
  - `Platform/Support/FakeWindowSystem.swift`:
    - It is an in-memory window table. It records every restore, park, focus and activateKoko call, and every position write.
    - `minimumWidths[windowID]` makes a restore narrower than a window's minimum land at that width.
    - `parkLandsAbove = 40` makes a park land 40 points above the requested point. This copies what real macOS did in Issue 05 of mvp-01-hardening, where windows sat 27 to 51 points higher.
    - `hungPIDs` makes an app's reads hang for 10 s.
    - `failingCalls` and `positionError` make calls fail.
    - It can hold calls until released, and `frontmostWindow` sets which window is frontmost.
    - The fake's realism is calibrated from observed Mac behaviour. That is a hint of which real behaviours already hurt.
  - `Platform/Support/AccordionStack.swift`, `OwnerDisplays.swift`, `CallLog.swift`, `RandomEngineRun.swift`.

## 1. One line per file - KokoCoreTests (all: no fake window system, reducer only)

Workspace lifecycle
- NewWorkspaceTests (19): new workspace, number or name, name prompt, confirm, cancel.
- DeleteTests (12): delete active or previous, refusal of the last one, windows follow the switch.
- DeleteConfirmationModelTests (10): delete dialog text/model.
- NamePromptModelTests (11): prompt model, validation, pre-filled name.
- FirstLaunchTests (12): first launch adopts managed windows into Workspace 1 and per display.

Switch / send / show all
- SwitchTests (16): switch restores members, parks the rest, focus choice, back-switch, left-alone.
- SwitchURLTests (2): koko:// switch URL parsing.
- SendTests (17): `switchToNumber` and `sendFrontWindow` (hotkeys 1-9 and with shift), last-member send.
- ShowAllTests (12): show all, its exit paths, interplay with build, send and new windows.
- ActivatedTests (11): app activation (⌘Tab, Dock) switches to a parked window's workspace.
- FocusedDisplaySwitchTests (11) and FocusedDisplayTests (7): focused display (ADR-0010) decides which display a switch acts on.
- MainDisplayReadsTests (5): what still reads the main display while another has focus.

Zones, snap, drag
- ZoneLayoutTests (18), ZoneGeometryTests (6), ZoneRectTests (1), ZoneGapTests (8), BuiltInTemplatesTests (4): pure zone geometry (ported from Plonk).
- DragTrackerTests (9): grab, move, shift, drag state machine.
- DropTests (14): drop on a zone, ⇧ drop makes a free placement, resize makes a free placement, drop on another display.
- ZoneOverlayModelTests (14): which zones to draw during a drag.
- PutInZoneTests (12): ⌃⌥⌘F1-F9 put the front window in a zone.
- CycleZoneTests (8): ⌃⌥⌘C cycles stacked windows in a zone.
- WindowUnderCursorTests (2).
- FrameTests (3).

Resize / dividers
- ZoneResizeTests (15): drag a divider or edge moves the split, snaps near 50%, restores neighbours, corner resize.
- ZoneDividerTests (4).
- ZoneSizeReportTests (12): a window that answers a restore larger than its zone gets a HUD size report.
- OtherAppMovesTests (14): a free window moved by its app or by hand updates the placement, with guards (restore pending, button down, drag).

Accordion, build mode, templates
- AccordionZoneTests (18): accordion marks, stack order, close, minimize, send-away and drag of a sibling.
- BuildModeTests (24), BuildModePanelModelTests (13): enter and leave build mode, pick a template, mark an accordion zone.
- BuiltInTemplatesTests (4), UserTemplatesTests (13): save, rename and overwrite your own template.

Variants, seats, gather
- VariantTests (28): ⌃⌥⌘L cycle, add, choose and delete a variant, window to zone by overlap, divider per variant.
- VariantDefinitionsTests (16): the settings.json copy of the variants.
- SeatsTests (28): seats (app per zone), outliving a window, ⇧ drop, rescue to the seat, minimized open.
- GatherTests (7): a variant change gathers the windows that are not seated.

Displays
- CrossingDisplaysTests (23): a window crossing displays by AX, by hand or ⇧ drop moves workspace, unsettled displays.
- DisplayAssignmentTests (7), DisplayIDTests (5): giving each display a workspace.
- DisplayChangeTests (14), DisplayChangeKeepsWorkspacesTests (21), OwnerDisplayChangeTests (4): plug, unplug, flap, arrangements A and B.
- MembersOnEveryDisplayTests (24): per-display members and frames.
- OtherDisplayWorkspaceTests (9): the empty workspace on the AW2724HF.
- MoveWorkspaceTests (14): ⌃⌥⌘→ and ⌃⌥⌘← move the shown workspace to another display.
- AppRulesTests (19): app rules, hidden workspace shows on the focused or preferred display.

Parking / rescue
- ParkingGeometryTests (3): park corner choice.
- RescueTests (9): a window left on no display or at a stale coordinate is rescued.
- BelowTheBarTests (11): windows over the menu bar get moved below it, once, without fighting the app.
- BarTopInsetTests (1).

Windows come and go
- ObservedTests (42): `observed` rule: new window joins, window id gone, app terminated, native-tab swap, button down, minimize, title.
- EligibilityTests (6): which windows are managed.
- LeftAloneComebackTests (4): left-alone windows restored.

Relaunch / state
- RelaunchTests (21): same boot versus reboot, match by pid, window id and process start.
- RuntimeStateCodecTests (32), SettingsCodecTests (35), IdentifierCodingKeyTests (4): persistence codecs.
- InvariantTests (31): the invariant checker (`invariantViolations()`) on good and bad states.

Focus border / hotkeys / settings / read model
- FocusBorderModelTests (10), FocusBorderSettingsTests (5).
- HotkeyBindingTests (10), HotkeyRowTests (16), HotkeySettingsTests (8), KokoCommandTests (8).
- SettingsWindowModelTests (21), SetupWindowModelTests (1), UserSettingsTests (9), StatusMenuModelTests (34), AppVersionTests (4).
- ReadModelTests (2), BarSnapshotTests (10), DebugWindowListTests (4): the JSON read model, the bar snapshot, the debug window list.
- RandomSequenceTests (4): see section 3.

## 2. One line per file - KokoPlatformTests

"FWS" means it uses FakeWindowSystem.

Engine over fakes
- EngineTests (8, FWS): grant to first scan to launch, hung app timeout, rule in settings.json.
- EngineTrustTests (6, FWS): services start and stop on trust edges, tip text.
- EngineEffectsTests (6, FWS): effect batches, revocation midway, a failed effect does not stop the batch.
- EngineDispatchTests (24, FWS): effect dispatch under slow, hung and escaping apps; newest focus wins; stale observations versus restore landing.
- EngineObservingTests (10, FWS): window-id check tick, scan in flight, revocation cancels.
- EnginePointerTests (17, FWS): mouse tap, grabbing the window from the CG list, ⇧ polling at 1/30 s, one scan on mouse-up.
- EngineHotkeyTests (22, FWS): register on grant, a hotkey becomes an event, ⌃⌥⌘F1-F3 via the window system, "No zone 3" HUD.
- EngineEveryDisplayTests (15, FWS): arrangement A, activation on the other display, ⌘Tab, a send keeps the display.
- EngineMenuTests (4, FWS): menu actions.
- EngineVariantsTests (12, FWS): variants writes and prompts.
- EngineTemplatesTests (17, FWS): save as template, rename.
- EngineSettingsTests (16, FWS): Settings window fields and Restore.
- EngineRuntimeStateTests (14, FWS): state.json set-aside by schema version, write once per event.
- EngineBarSnapshotTests (10, FWS): snapshot.json is written after state and before the post.
- SingleInstanceTests (2, FWS), DebugProbesTests (10, FWS).
- EngineRandomSequenceTests (3): see section 3.

Adapters, no fake window system
- AccessibilityPlanTests (9): how a Chrome window looked on the owner's Mac (Issue 15), AX plan decisions.
- AccessibilityWorkerTests (4), AccessibilityEntryResetterTests (2), AppAnswerReadingTests (2): AX worker lifetime and answer parsing, with fake data.
- WindowListReaderTests (2), CoordinateFlipTests (3), BootSessionReaderTests (6).
- HotkeyTests (10), LaunchAtLoginTests (8), PanelPlacementTests (9), FocusBorderTests (3), ZoneOverlayTests (4), ZoneOverlayAppearanceTests (3): panel and overlay frame math per display. These do not draw.
- Live*: LiveSettingsFileTests (19), LiveRuntimeStateFileTests (4), LiveSchedulerTests (1), LiveMouseTapTests (2), LiveNativeTilingDetectorTests (6), LiveTrustSourceTests (7), LiveSystemNotificationCenterTests (1), LiveDeskChangeNotifierTests (1).
- EventLogLineTests (11), ProbeTextTests (4), EffectFailureSummaryTests (3).

## 3. Random sequence helpers - a catalogue of user actions

**Core: Tests/KokoCoreTests/Support/RandomEvents.swift, driven by RandomSequenceTests.** Seeds 1, 42 and 20_261_117, 1000 events each. After each event it checks `invariantViolations()` and that a replay gives the same state. Its documented vocabulary:
- Windows: open, close, move, swap native tab, minimize, retitle.
- Apps: launch, quit, hide, stop answering. One app keeps a minimum width that a narrower restore does not go below.
- Displays: plugged, unplugged, made main.
- System: session lock; koko quit then relaunch from runtime state, same boot or after a reboot; app rules applied after each launch; a variant added by hand to settings.json.
- User activation: ⌘Tab or Dock, which can hit shown, parked or untracked windows.
- Workspaces: switch, create new then confirm or cancel the name prompt, rename, delete.
- Hotkeys: switch, send (focus the window, then send to a number), show all, put in zone, cycle zone, cycle variant.
- Build mode: enter and leave, pick a template, mark a zone accordion, add, choose and delete a variant.
- Drags: move or resize, toggle ⇧, drop, other events arriving mid-drag.
- Desk model: the simulated desk carries out effects, so parked windows sit at the park point until one "escapes" back onto a display, and a settled-display flag is simulated.

Further RandomSequenceTests scenarios: random first launches with some windows left alone; shown, parked and untracked activations in both views with left-alone windows brought back.

**Platform: Tests/KokoPlatformTests/Support/RandomEngineRun.swift, driven by EngineRandomSequenceTests.** It runs the Engine over the fakes. `Input` vocabulary:
- Trust: grant, revocation, sameReading.
- Windows: windowOpened (signalled or not), windowClosed, windowMoved, titleChanged.
- Apps: appLaunched, appQuit, appActivated, focusChanged, appStopsAnswering, appAnswersAgain.
- Displays and menu: displaysChanged, menuSwitch, menuNewWorkspace.
- Pointer: pointerDown, pointerDrag, pointerUp.
- Timing: callsHeld, callsReleased, nextCallFails, clockAdvanced (past the title-write delay), scanHeld(during:), together(a,b) (two inputs with no drain between them), quit.
- Checks:
  - it touches no window while untrusted;
  - state is written before effects run;
  - the same seed gives the same window-system calls and final state.

## 4. Families: what is proven, and what only a real desk shows

Every "Gap" item below is inferred from the fakes and the test names I read. It is not a list of known bugs.

### Workspace lifecycle (new, rename, delete)
- Proven:
  - New workspace gets one variant ("Variant 1", Halves) and takes the lowest free number, or none past 9.
  - Prompt opens, confirm renames, blank keeps the pre-filled name, cancel returns to the previous workspace.
  - Switching away from a workspace being built ends build mode.
  - Delete moves windows to the destination, is refused for the last workspace, never targets a workspace shown on another display, and closes the prompt.
  - The menu's New workspace parks every window.
- Gap (real desk): that all existing windows really disappear off screen after New workspace, and how long it takes. The real prompt and panel UI (focus, typing, Return and Esc in a real NSPanel). The delete dialog itself. A window of a deleted workspace being really restored on screen.

### Switch
- Proven:
  - Restore members at their last frames, park the rest, focus the last-focused member (or lowest key when none), back-switch toggles.
  - Left-alone windows are untouched.
  - A switch to an empty workspace activates koko.
  - Switch by hotkey, URL (`koko://`) or menu row. Per-display focus.
  - Newest focus wins in the Engine, an app that hangs does not block the others, and a restore landing is not undone by an older scan.
- Gap:
  - Real AX position and size writes landing and being read back.
  - Real focus: does the target window really become key and frontmost? Do apps steal focus back?
  - Parked windows really sitting at the park corner. Real macOS moved a park 27 to 51 points higher; the fake imitates that with a fixed 40.
  - Latency with many windows. Apps that are slow, hung or full-screen.
  - Spaces and native fullscreen. Minimized windows. Windows of other Spaces.

### Send
- Proven:
  - Send front window to N moves membership and parks it, focuses the next member or koko, and sends nothing for an unknown number.
  - A send when the last member is sent. Send during show all.
  - After a send, ⌘Tab to a window parked elsewhere switches to it (Finder's windows too).
- Gap: real front window detection (frontmost app versus key window). Real ⌃⌥⌘ digit keys delivered by the real hotkey service, with keyboard layouts and conflicts with system shortcuts (the tests only prove the registry is called). Real HUD text on screen.

### Show all
- Proven: restores every parked window at its last frame and keeps memberships. A second press is a no-op. Exit paths: switch, enter build mode, new workspace; new windows, sends and mouse-down arming during show all.
- Gap: windows really stacking and overlapping on screen. Restoring many windows at once with real timing. The real visual state of the overlay.

### Zones / snap / drag
- Proven:
  - Geometry of every built-in layout and gap.
  - Drag state machine; drop on a zone becomes the placement and a restore; ⇧ gives a free placement; an outside drop is free; a resize is free.
  - Zone overlay model; ⌃⌥⌘F1-F9 equals a drop; "No zone n" HUD.
  - Engine: the grabbed window comes from the CG list under the cursor, a ⇧ poll runs at 1/30 s, mouse-up gives exactly one scan.
- Gap:
  - A real mouse-down, drag and mouse-up through the real event tap (LiveMouseTapTests has 2 tests).
  - Which window is under the cursor. Overlays across two displays, drawn over the Dock or a full-screen app.
  - A real drag of a title bar, and an app's own handling of it (snap back, tab tear-off, Stage Manager).
  - ⇧ key state read from the real keyboard.
  - A drag that starts outside the title bar.

### Resize / dividers
- Proven: moving the middle edge changes the split (62%), snaps near 50%, moves several zones of Priority or thirds, a corner resize moves two dividers, an outer edge gives a free placement, a left-alone window is not restored.
- ZoneSizeReport proves what the code does when a window answers a restore larger than its zone: it shows a HUD size line, makes no second restore, keeps the zone placement, and announces once.
- Gap:
  - Real min sizes of real apps (Terminal, Chrome, Xcode, System Settings). The fake has `minimumWidths` for width only; there is no min height or fixed-size model.
  - Whether a real app answers at its min size. Real resize handles of real windows.
  - AX settle timing: a window that moves in two steps (the "answers partway then resizes again" case is simulated with scripted answers).

### Accordion
- Proven: stack layout with window-key order, close, minimize and restore, send-away, free drop, a sibling closing during a drag, focus only raises (no move), Halves replaces the marks, ⌃⌥⌘C cycles.
- Gap: real raise-on-focus behaviour. Z-order of overlapping real windows. Real windows minimized to the Dock and coming back.

### Build mode / templates
- Proven: enter, leave and toggle; picking a template restores windows to plain zone frames; user templates are saved, renamed and overwritten (name validation in Engine tests); the panel model.
- Gap: the real build-mode panel and overlay UI, clicks on a template card, the zone numbers drawn on screen, and the real window under the overlay.

### Variants / seats / gather
- Proven: ⌃⌥⌘L cycles. A stacked variant and back restores each window to its side. Windows go to the zone with the most overlap. Dividers are per variant. Seats follow the app (new windows of a seated app open in the zone, a seat outlives its window, ⇧ drop seats). A window seated while it opens minimized gets no effect. Gather puts non-seated windows somewhere sane. settings.json variants are sent at launch.
- Gap: real new-window timing of a seated app. Opening a window means a launch delay, a first AX read and a default frame the app picks. Apps that open windows with their own placement or that restore their own saved frames.

### Displays (crossing, change, owner display, preferred display, workspace move)
- Proven (the largest family: about 130 tests; arrangements A and B of the owner's MacBook plus AW2724HF):
  - Each display has its own workspace and members.
  - A window moved to the other display by hand, by AX or by ⇧ drop changes workspace, unless displays are unsettled.
  - Tall window ⇧ dropped with cursor on one display and centre on the other.
  - Unplug or replug and flap keep each display's workspace. An unplug while the prompt is open closes the prompt.
  - Focused-display logic. ⌃⌥⌘→ and ⌃⌥⌘← move a workspace. Preferred display used only when connected.
- Gap:
  - Real displays: only these two models are in the fixtures, with fixed scale and arrangement. Real hot-plug timing (the "settled" window), Retina scale and negative coordinates, a different arrangement, a third display, mirroring, a notch or Dock position, and the real coordinate flip between AX and AppKit (CoordinateFlipTests uses fixed numbers).
  - Real menu bar height per display. The "Displays have separate Spaces" setting.

### Parking / rescue
- Proven: park corner choice. Rescue of a window on no display, a stale one after an unplug, or an unknown one at relaunch. Waits while the mouse button is down. A parked window seen at the park point is not rescued, so a parked tab swap re-binds. Windows over the menu bar are moved down once and not fought over.
- Gap: whether macOS really lets a window sit off screen (macOS clamps; observed 27-51 pt higher). Whether real apps (Chrome, Slack, Electron) move themselves back from the park point. Real windows pushed past the edge of a real display.

### Windows come and go (new window, closed, quit app, missing apps, app rules)
- Proven:
  - A new managed window joins the workspace shown on its display.
  - A new window seen while the button is down joins only after the button is up.
  - A window gone from the CG list leaves its workspace, and an app that quit leaves even while the CG list still shows it.
  - A native-tab swap is rebound. Titles are updated. Unmanaged or ineligible windows are skipped (EligibilityTests).
  - App rules put a ruled window on its workspace and show a hidden workspace on the right display, taking the keyboard.
  - App rules and apps that are not answering are handled by the window list.
- Gap:
  - Real window lifecycle events and timing (a new window appears in CG before AX).
  - Real app windows: sheets, dialogs, panels, popovers, palette windows, full screen, tabbed windows, helper processes, apps with no AX permission. Eligibility with real AX subroles (AccessibilityPlanTests covers one Chrome window captured in Issue 15 only).
  - Real "missing app" case: rule app not installed or not running.
  - Real quit and launch.

### Relaunch / crash recovery
- Proven:
  - Same boot: windows match on pid, window id and process start (with a 0.5 s tolerance). A window whose process start differs is dropped.
  - Non-answering apps are matched through the window list.
  - After a reboot nothing is carried over (windows are re-adopted).
  - Clean-quit flag; state.json versions 1 to 5 are set aside; a corrupt file is set aside under a bad name.
  - A relaunch starts on the first variant; rescue at relaunch.
  - Runtime state and settings are written and read on a real disk (Live*FileTests).
- Gap: a real kill -9 or crash and real relaunch (process start times and window ids from a real system; reuse of window ids and pids). The real boot session id. A real login item start. State written while parked windows are really off screen.

### Focus border
- Proven: model only: outlines the focused zoned window at its shown frame; none for free, left-alone, parked or other-display windows or during a drag; panel placement math on arrangement A.
- Gap: the real border panel drawn over real windows, following a moving window, z-order, colour and width, and across displays. No test reads pixels.

### Hotkeys / settings
- Proven: binding parsing, rows, conflicts, registration on grant edge and unregistration on revoke, a hotkey becomes an event, an unavailable hotkey is listed. Settings window model, codec and file round-trip. Launch at login logic with a fake service.
- Gap: real Carbon or event-tap key delivery, key repeat, a hotkey taken by another app, a modifier-only edge case, the real Settings window, real SMAppService registration, and the Accessibility trust prompt (EngineTrustTests uses a fake trust source and the tip text).

### Read model
- Proven: ReadModelTests (2 tests): the JSON for two displays, a zoned and a free window, an empty and a hidden workspace; BarSnapshotTests; Engine writes snapshot.json after state.json and before the post, one write at a time, quit waits for it.
- Gap: the file really read by an external reader (the menu bar or a CLI) after a real switch. Real notification delivery (LiveSystemNotificationCenter has 1 test). This is the easiest thing for an e2e to assert: read snapshot.json (and the state file) after a real flow.

## 5. Not covered by any family above

- Real native macOS tiling (LiveNativeTilingDetectorTests only checks reading a default).
- Single-instance detection with a second real koko.
- Real Space switching and full-screen apps.
- Real performance or latency budgets. FakeScheduler uses a virtual clock; only LiveSchedulerTests (1 test) runs in real time.
- Real HUD and panel rendering. PanelPlacement and overlay tests check only frames.
- Multi-user concerns (Fast User Switching, session lock): RandomEvents only simulates the lock.

## 6. Suggested e2e priorities (from the gaps)

1. A switch, then read snapshot.json and AX frames of real apps. Measure the park position and the time to settle.
2. A real drag-snap and a real divider resize with at least one app that has a minimum size.
3. A real display add or remove, then workspace per display.
4. A kill -9 relaunch with real window ids.
5. A new window of a ruled or seated app, with real timing.
6. A real ⌘Tab to a parked window.
7. A rescue of a window the real macOS places off screen.
