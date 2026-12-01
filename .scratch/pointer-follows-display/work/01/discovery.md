# 01 discovery: the pointer follows a switch to another display

Builds on the switch rule in `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (ADR-0010, owner question 1), the waiting-place settings keys (`WaitingPlaceSettings`, `setWaitingPlaceSettings`) and the `EffectDispatcher`. Only what differs is listed.

Re-checked against main at 1443c80d (after Issue 09 of apps-come-back): the references below still hold; only `RandomSequenceTests.swift:739` moved to `:740`.

## Files that change

### Core

- `Sources/KokoCore/Events/Effect.swift:11-25`: a new case, `movePointer(to: CGPoint, display: Frame)`.
  - `to` is the point the pointer goes to.
  - `display` is the target display's whole `frame`, so the platform can tell whether the pointer is already there (decision 3) without looking displays up.
  - The type comment at `:3-10` gains "then the pointer move" after the focus or koko's activation. A "Show all ended" announcement still comes after it (`WorkspaceState+Handle.swift:37`).
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:33-36` `switchTo(_:on:)`:
  - Before `switchDesk`, it notes `display(otherThan: display, showing: target)` (`:73`), only when `desk.shown[display] != nil`, which is the same guard `switchDesk` takes at `:41`.
  - When that display exists, `pointerFollowsDisplay` is on and `drag == .idle` (`WorkspaceState.swift:38`), it appends one `movePointer` after `moves + focus`.
  - The point is the centre of the focused window's `.shown(frame:)` when the focus is `.focus(window:)`. `focusEffect` (`:375-381`) only focuses a shown member, so the frame is always there. When the focus is `.activateKoko`, the point is the centre of that display's `visibleFrame`.
  - The point is clamped into the display's `visibleFrame`, because a window that straddles two displays can have its centre on the other one, or on none.
- **Why `switchTo` and not `switchDesk` (`:40-55`).** `switchDesk` is also called by app rules (`WorkspaceState+AppRules.swift:124`): a ruled newcomer whose workspace another display shows takes the same branch. A pointer move there would jump the pointer each time a ruled app opened, against decision 1. The other callers of `switchDesk` are `followComebacks` (`WorkspaceState+Observed.swift:563`, hidden workspaces only) and `delete` (`WorkspaceState+Delete.swift:86`, `.moves` only).
- **Callers of `switchTo`.**
  - These reach the branch:
    - `.switchTo` (`Handle.swift:96`), from the menu row (`StatusMenuModel.swift:133`).
    - `.switchToNumber` (`Handle.swift:101`), from the ⌃⌥⌘ digit and `koko://switch`.
    - `switchToPrevious` (`Switch.swift:97`), from ⌃⌥⌘B.
  - These never reach it:
    - `activate` (`WorkspaceState+Activated.swift:66`) runs only behind `isHidden` at `:60`.
    - `delete` (`WorkspaceState+Delete.swift:83`) gets only hidden workspaces from `deleteDestination` (`:14-27`).
    - `createWorkspace` (`Switch.swift:142`) switches to a freshly minted workspace.
    - `switchTo(number:on:)` in `WorkspaceState+Send.swift:10` is the digit path above.
    - The CLI is refused at `CommandResolver.swift:85-90` or sent as `moveWorkspaceToDisplay` at `:135-136`.
- `Sources/KokoCore/Workspace/WorkspaceState.swift:86-93`: a transient `pointerFollowsDisplay = true`, next to `waitingPlaceSettings`, with the same comment. It also goes in the transient list comment at `:205-209`.
- `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:34`: `persistedPart` resets the field, so `state.json` never carries it.
- **Carried across the launch:** `firstLaunch` (`WorkspaceState+Handle.swift:280-284`) does `self = WorkspaceState()`, and `relaunch` (`WorkspaceState+Relaunch.swift:68-72`) does `self = persisted`. Each keeps `pointerFollowsDisplay` by hand, as both keep `accordionPadding` and `waitingPlaceSettings`. The Engine sends the settings before `.launched`, so without this a `false` goes back to `true` at every launch.
- `Sources/KokoCore/Events/Event.swift:86-89`: a new event, `setPointerFollowsDisplay(Bool)`.
  - `WorkspaceState+Handle.swift:28` accepts it before the launch, as it accepts `setWaitingPlaceSettings`.
  - `:136` sets the field and returns `[]`.
  - The Handle comment at `:4-5` names it.
- `Sources/KokoCore/Settings/UserSettings.swift:34-71,93`: `pointerFollowsDisplay: Bool`, `true` by default, with an init parameter. The comment says "No Settings window row: a hand edit applies at the next launch", as `waitingPlaceSeconds` says.
- `Sources/KokoCore/Settings/UserSettings+Codable.swift`:
  - The key goes in `CodingKeys` (`:9-13`).
  - The decoder (near `:53-74`) reads `(try? container.decodeIfPresent(Bool.self, forKey: .pointerFollowsDisplay)) ?? builtIn.pointerFollowsDisplay`. `JSONDecoder` is strict here, checked with a script: `0`, `1` and `"false"` give nil, so they read as `true`. No extra type check is needed.
  - The encoder (near `:123-128`) always writes the key.

### Platform

- `Sources/KokoPlatform/Engine/Engine+Launch.swift:37-38`: sends `.setPointerFollowsDisplay(settings.pointerFollowsDisplay)` after the other two settings sends and before `.launched`. The comment at `:20-24` names it.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:63,135,189`: the new event joins the `.default` list, gets the text `"setPointerFollowsDisplay \(isOn)"`, and joins the not-a-switch list. The batch line already counts effects (`:38-47`).
- `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:8-45`: two synchronous calls.
  - `pointerLocation() -> CGPoint?` reads `CGEvent(source: nil)?.location`, which is global display coordinates, origin at the main display's top-left: the core's space (SW-41, `Frame.swift:3-4`). Not `NSEvent.mouseLocation`, which is bottom-left.
  - `warpPointer(to: CGPoint)` calls `CGWarpMouseCursorPosition`, then `CGAssociateMouseAndMouseCursorPosition(1)`.
  - Both are implemented in `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift`.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift`:
  - `enqueue` (`:200-204`) carries out `movePointer` at once, on no lane, as it shows an announcement. It reads `pointerLocation()` and returns when `display.rect.contains` it. Otherwise it warps, and logs the move to the `effects` logger. `dispatch` already checks `isRunning` (`:99`).
  - `carryOut` (`:252`) gets a `case .movePointer: break` like `.announce`.
  - `requestsKeyboard` (`:279`) returns false for it; `lanePID`, `window` and `movedWindow` (`:285-306`) return nil; `failureSummary` (`:312-320`) returns `"movePointer"`.
  - Several comments say only an announcement has no lane: `:17`, `:253`, `:283-284`, `:293` and `:301`. Each now names the pointer move too.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift`: a settable `pointerLocation` and a separate `warps: [CGPoint]` record, not a new `Call` case.
  - A new case would break every exhaustive switch over `Call`: `EngineEveryDisplayTests.swift:94,217,270,440,606,705,1038,1150`, `EngineEffectsTests.swift:86`, `EngineDispatchTests.swift:93` and `EngineRequestTests.swift:1365,1552`.
  - It would also put an off-lane warp into `RandomEngineRun`'s call-order comparison.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift:850-857`: `call(for:)` maps `.movePointer` to nil.

### Exhaustive switches that stop compiling (SW-40, `docs/swift.md:110`)

Re-check each with `swift build --build-tests`; the compiler lists the rest.

- Over `Effect`, in tests:
  - `FocusedDisplaySwitchTests.swift:66,151`
  - `RandomSequenceTests.swift:178,384-385,740`
  - `Support/RandomEvents.swift:754`
  - `OwnerDisplayChangeTests.swift:139`
  - `GatherTests.swift:60`
  - `WaitingPlacesElsewhereTests.swift:43`
  - `DisplayChangeKeepsWorkspacesTests.swift:47,126-127`
  - `AppRulesTests.swift:785`
  - `MoveWorkspaceTests.swift:69`
- Over `Event`: `RandomSequenceTests.swift:427,682`.

### Tests whose expectations change (the new behaviour, not weakened tests)

- `FocusedDisplaySwitchTests.swift:190` ("a switch to the workspace the other display shows only focuses…"): the effects end with the `movePointer`.
- `:216` (the show-all collision): the batch ends `focus, movePointer, announce("Show all ended")`.
- `EngineVariantsTests.swift:112`: `.launched` moves from `dropFirst(2)` to `dropFirst(3)`, with `.setPointerFollowsDisplay(true)` third.
- Found in the build: `OtherDisplayWorkspaceTests` (both switch tests end with `activateKoko`, then the pointer move) and `MembersOnEveryDisplayTests` ("after an unplug and a replug a switch to the external display's workspace moves nothing") count the pointer move too.

### Docs

- `docs/spec/switching-and-show-all.md:74`: the section gains the pointer move, where it lands, the "already there" rule, the drag rule and the `pointerFollowsDisplay` key. `:76` stays, since `koko switch` refuses this move. The Evidence line at `:78` cites `Switch.swift:35-50`; it should be `:33-55`, as in the Issue text.
- `docs/spec/persistence-and-recovery.md:137` ("The settings file"): `pointerFollowsDisplay` joins the list of keys.
- `docs/manual-checks.md`: a new check 24, as the Issue's **E2E** describes it.

## Plan (test first, one commit each)

1. **Core: the pointer move** (`FocusedDisplaySwitchTests.swift`). Write these first and see them fail:
   - The switch to the workspace the other display shows ends with `.movePointer(to: centre of Notes 21 / Terminal 11, display: that display's frame)`.
   - With no window shown there, it ends with `.activateKoko`, then the centre of that display's `visibleFrame`.
   - A switch that keeps the focused display issues no `movePointer`.
   - With show all on, the order is re-assert (restores, parks), focus, pointer move, announcement.
   - With a drag under way (`drag != .idle`), the same switch issues no `movePointer`.
   - A window whose centre is off its display gives a point inside that display's `visibleFrame`.
   - A ruled newcomer whose workspace the other display shows issues no `movePointer` (`AppRulesTests.swift`). This pins the `switchTo` / `switchDesk` split. Build: no new test; `AppRulesTests` "a switch rule's window opening on the MacBook moves to the AW2724HF that shows its workspace and takes the keyboard" already asserts the exact effects, which pins it.
   - An activation that switches to a hidden workspace issues no `movePointer`. Build: dropped; that path never reaches the other-display branch, so the test could not fail.
   
   Then implement `switchTo`, add `.movePointer` to the exhaustive switches above, and update `:190` and `:216`.
2. **Core: the setting** (`SettingsCodecTests.swift`, next to `:395-428`):
   - A missing key, `0`, `1`, `"false"` and `null` read as `true`.
   - `false` reads as `false`.
   - The key is always written, default included.
   
   A core test sends `.setPointerFollowsDisplay(false)` **before** `.launched`, for both a first launch and a relaunch (the pattern of `WaitingPlaceTests.swift:311-316`), and checks that the same switch then issues no `movePointer`. That test fails if `firstLaunch` or `relaunch` drops the field.
   
   Then add `UserSettings`, the codec, the event, `Handle` (accept before launch, carry in `firstLaunch` and `relaunch`), `persistedPart`, and `.setPointerFollowsDisplay` in the `Event` switches.
3. **Platform: the dispatch and the launch** (`EngineEffectsTests.swift` or `EngineDispatchTests.swift`, with `FakeWindowSystem`):
   - With the fake pointer outside `display`, `movePointer` records one warp to the point.
   - With it inside, it records none.
   - With the dispatcher stopped, it records none.
   - In `EngineVariantsTests`, `UserSettings(pointerFollowsDisplay: false)` sends `.setPointerFollowsDisplay(false)` before `.launched`, and `:112` is updated.
   
   Then add `WindowSystem`, `LiveWindowSystem`, the dispatcher and its comments, `RandomEngineRun`, the launch send, and an `EventLogLineTests` case.
4. **Docs**: `switching-and-show-all.md:74` and the `:78` Evidence line, `persistence-and-recovery.md:137`, and manual check 24.

## Defaults taken

- **A new event, not a field in an existing one.** `setPointerFollowsDisplay(Bool)` is sent at launch, next to `setWaitingPlaceSettings`. A field on `WaitingPlaceSettings` would put an unrelated key in that type's log text and tests. Decision 4's "the event that carries the settings" is read as "the way settings reach the core". *Owner's call pending: see the summary of this run.*
- **Read once at launch.** There is no Settings window row and no reload, the same as the waiting-place keys.
- **No pointer move during a drag.** A hotkey switch while the left button holds a window would make the next `leftMouseDragged` report the other display, and the held window would jump. The Issue says a pointer move must never move a window, so the core issues none while `drag != .idle`.
- **The point is clamped into the target display's `visibleFrame`.**
- **The warp runs at once, on no lane.** It is a synchronous CoreGraphics call with no app to wait on, so it can run before the focus lands on its app's lane. The point comes from the state, not from where the window ends up, so the order doesn't change where the pointer lands. With rapid switches, the last warp wins without any queue.
- **"Already there" means the display's whole `frame`**, not its visible frame. A pointer on that display's menu bar or Dock stays put.
- **`CGWarpMouseCursorPosition`, not a posted `mouseMoved` event**, as the Issue says.
  - The warp posts no event (Apple: "without generating or posting an event", [Quartz Display Services, Mouse Cursor](https://developer.apple.com/library/mac/documentation/GraphicsImaging/Conceptual/QuartzDisplayServicesConceptual/Articles/MouseCursor.html)).
  - koko's mouse tap listens only to left down, dragged and up (`LiveMouseTap.swift:15-17`).
  - So a warp with no button down can't arm a drag. The drag rule above covers the button-down case.
- **Re-associate after the warp.** `CGAssociateMouseAndMouseCursorPosition(1)` is the workaround GLFW and SDL use against the short freeze after a warp. Apple does not document it as a fix.

## Risks / not done

- Nothing runs live. Four things are only checked against docs and code:
  - that the warp takes the core's top-left space;
  - that it needs no Accessibility or Input Monitoring grant;
  - the freeze after a warp;
  - that re-associating removes the freeze.
  
  Apple's pages don't state the origin. yabai passes `CGDisplayBounds` points straight to the warp ([window_manager.c](https://github.com/koekeishiya/yabai/blob/master/src/window_manager.c)). Manual check 24 is the real gate, and the owner has not hand-checked multiple displays.
- If the freeze is still there with the re-associate call, the fallbacks are `CGEventSource.setLocalEventsSuppressionInterval(0)` or a posted `mouseMoved` event, as AeroSpace's `move-mouse` does. Both are left for later.
- `focusDisplay` (`koko focus-display` and the Workspaces page's arrange button) does not move the pointer. This is the owner's decision; the reasons are in the Issue's Comments. Do not add it.
