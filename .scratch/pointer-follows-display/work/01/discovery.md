# 01 discovery: the pointer follows a switch to another display

Builds on the switch rule in `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (ADR-0010, owner question 1), the waiting-place settings keys (`WaitingPlaceSettings`, `setWaitingPlaceSettings`) and the `EffectDispatcher`. Only what differs is listed.

## Files that change

- `Sources/KokoCore/Events/Effect.swift:11-25`: a new case, `movePointer(to: CGPoint, display: Frame)`. `to` is the point the pointer goes to, and `display` is the target display's whole `frame`, so the platform can tell whether the pointer is already there (decision 3) without looking displays up. The type comment at `:3-10` gains "then the pointer move" after the focus or koko's activation.
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:33-36` `switchTo(_:on:)`:
  - Before `switchDesk`, it notes `display(otherThan: display, showing: target)` (`:73`), only when `desk.shown[display] != nil`, which is the same guard `switchDesk` takes at `:41`.
  - When that display exists and `pointerFollowsDisplay` is on, it appends one `movePointer` after `moves + focus`. The point is the centre of the focused window's `.shown(frame:)` when the focus is `.focus(window:)`, and the centre of that display's `visibleFrame` when it is `.activateKoko`.
  - The change goes in `switchTo`, **not** in `switchDesk` (`:40-55`). `switchDesk` is also called by app rules (`WorkspaceState+AppRules.swift:124`): a ruled newcomer whose workspace another display shows takes the same branch. If the pointer move sat there, it would jump every time a ruled app opened, which goes against decision 1. Its other callers are `followComebacks` (`WorkspaceState+Observed.swift:563`, which switches only to a hidden workspace, so it never takes this branch) and `delete` (`WorkspaceState+Delete.swift:86`, which takes `.moves` only).
- `Sources/KokoCore/Workspace/WorkspaceState.swift:86-93`: a transient `pointerFollowsDisplay = true`, next to `waitingPlaceSettings`, with the same comment. `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:34` resets it in `persistedPart`, so `state.json` never carries it.
- `Sources/KokoCore/Events/Event.swift:86-89`: a new event, `setPointerFollowsDisplay(Bool)`. `WorkspaceState+Handle.swift:28` accepts it before the launch, as it accepts `setWaitingPlaceSettings`, and `:136` sets the field and returns `[]`. The Handle comment at `:4-5` names it too.
- `Sources/KokoCore/Settings/UserSettings.swift:34-71,93`: `pointerFollowsDisplay: Bool`, `true` by default, with an init parameter. The comment says "No Settings window row: a hand edit applies at the next launch", as `waitingPlaceSeconds` says.
- `Sources/KokoCore/Settings/UserSettings+Codable.swift`:
  - The key goes in `CodingKeys` (`:9-13`).
  - The decoder (near `:53-74`) reads `(try? container.decodeIfPresent(Bool.self, forKey: .pointerFollowsDisplay)) ?? builtIn.pointerFollowsDisplay`. `JSONDecoder` is strict here, checked with a script: `0`, `1` and `"false"` give nil, so they read as `true`. No extra type check is needed.
  - The encoder (near `:123-128`) always writes the key.
- `Sources/KokoPlatform/Engine/Engine+Launch.swift:37-38`: sends `.setPointerFollowsDisplay(settings.pointerFollowsDisplay)` next to the other two settings sends. The comment at `:20-24` names it.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:63,135,189`: the new event joins the `.default` list, gets the text `"setPointerFollowsDisplay \(isOn)"`, and joins the not-a-switch list. The batch line already counts effects (`:38-47`), so the `movePointer` shows up in that count. The dispatch line below names it.
- `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:8-45`: two synchronous calls.
  - `pointerLocation() -> CGPoint?` reads `CGEvent(source: nil)?.location`, which is global display coordinates, origin at the main display's top-left: the core's space (SW-41, `Frame.swift:3-4`). Not `NSEvent.mouseLocation`, which is bottom-left.
  - `warpPointer(to: CGPoint)` calls `CGWarpMouseCursorPosition`, then `CGAssociateMouseAndMouseCursorPosition(1)`.
  - Both are implemented in `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift`.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift`:
  - `enqueue` (`:200-204`) carries out `movePointer` at once, on no lane, as it shows an announcement. It reads `pointerLocation()` and returns when `display.rect.contains` it. Otherwise it warps, and logs the move to the `effects` logger.
  - `carryOut` (`:252`) gets a `case .movePointer: break` like `.announce`.
  - `requestsKeyboard` (`:279`) returns false for it; `lanePID`, `window` and `movedWindow` (`:285-306`) return nil; `failureSummary` (`:312-320`) returns `"movePointer"`.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:40-48`: `Call.warpPointer(CGPoint)` and a settable `pointerLocation`.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift:850-857`: `call(for:)` maps `.movePointer` to nil, or to `.warpPointer` when the run checks it.
- Tests that pin the exact effect list of this branch change to expect the pointer move. This is the new behaviour, not a weakened test:
  - `Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift:190` ("a switch to the workspace the other display shows only focuses…") and `:216` (the show-all collision).
  - Any `RandomSequenceTests` assertion on a switch's effect count. The Issue's tests show which.
- `docs/spec/switching-and-show-all.md:74`: the section gains the pointer move, where it lands, the "already there" rule, and the `pointerFollowsDisplay` key. `:76` stays as it is, because `koko switch` refuses this move and so never moves the pointer.
- `docs/manual-checks.md`: a new check 24, as the Issue's **E2E** describes it.
- The `settings.json` keys list, if a spec lists them (`docs/spec/` around the waiting-place keys). Find it with `grep -rn waitingPlaceSeconds docs/`.

## Plan (test first, one commit each)

1. **Core: the pointer move** (`FocusedDisplaySwitchTests.swift`). Write these first and see them fail:
   - The switch to the workspace the other display shows ends with `.movePointer(to: centre of Notes 21 / Terminal 11, display: that display's frame)`.
   - With no window shown there, it ends with `.activateKoko`, then the centre of that display's `visibleFrame`.
   - A switch that keeps the focused display issues no `movePointer`.
   - With show all on, the order is re-assert (restores, parks), then focus, then the pointer move.
   - A ruled newcomer whose workspace the other display shows issues no `movePointer` (`AppRulesTests.swift`). This pins the `switchTo` / `switchDesk` split.
   
   Then implement `switchTo` and update the two existing expectations at `:190` and `:216`.
2. **Core: the setting** (`SettingsCodecTests.swift`, next to `:395-428`):
   - A missing key, `0`, `1`, `"false"` and `null` read as `true`.
   - `false` reads as `false`.
   - The key is always written, default included.
   
   A core test: after `.setPointerFollowsDisplay(false)` the same switch issues no `movePointer`. Then add `UserSettings`, the codec, the event, `Handle` and `persistedPart`.
3. **Platform: the dispatch** (`EngineEffectsTests.swift` or `EngineDispatchTests.swift`, with `FakeWindowSystem`):
   - `movePointer` with the fake pointer outside `display` records one `warpPointer(to:)`.
   - With the pointer inside, it records none.
   - With the dispatcher stopped, it records none.
   
   Then add `WindowSystem`, `LiveWindowSystem`, the dispatcher, `RandomEngineRun`, and the Engine launch send with its `EventLogLineTests` case.
4. **Docs**: `switching-and-show-all.md:74`, manual check 24, and the settings keys list.

## Defaults taken

- **A new event, not a field in an existing one.** `setPointerFollowsDisplay(Bool)` is sent at launch, as `setWaitingPlaceSettings` is. Adding the flag to `WaitingPlaceSettings` would put an unrelated key in that type's log text and tests. The Issue's "the event that carries the settings" reads as "the way settings reach the core", and this is that way.
- **Read once at launch.** There is no Settings window row and no reload, the same as the waiting-place keys.
- **Which paths move the pointer.** The paths that reach the branch are ⌃⌥⌘ and a number, ⌃⌥⌘B, the menu row and `koko://switch` (the bar). `koko switch` is refused for this case in `CommandResolver` (spec `:76`), so it never gets there. `koko focus-display` (`focusDisplay`, `Switch.swift:85`) moves the keyboard to a display without a switch, and decision 1 leaves it alone.
- **The warp runs at once, on no lane.** It is a synchronous CoreGraphics call with no app to wait on, so it can run before the focus lands on its app's lane. The point comes from the state, not from where the window ends up, so the order doesn't change where the pointer lands. With rapid switches, the last warp wins without any queue.
- **"Already there" means the display's whole `frame`**, not its visible frame. A pointer on that display's menu bar or Dock stays put.
- **`CGWarpMouseCursorPosition`, not a posted `mouseMoved` event**, as the Issue says.
  - The warp posts no event (Apple: "without generating or posting an event", [Quartz Display Services, Mouse Cursor](https://developer.apple.com/library/mac/documentation/GraphicsImaging/Conceptual/QuartzDisplayServicesConceptual/Articles/MouseCursor.html)).
  - koko's mouse tap listens only to left down, dragged and up (`LiveMouseTap.swift:15-17`). So the Issue's worry, that a warp might arm a drag, cannot happen. No test is needed beyond that reading.
- **Re-associate after the warp.** `CGAssociateMouseAndMouseCursorPosition(1)` is the workaround GLFW and SDL use against the short freeze after a warp. Apple does not document it as a fix.

## Risks / not done

- Nothing runs live. Four things are only checked against docs and code:
  - that the warp takes the core's top-left space;
  - that it needs no Accessibility or Input Monitoring grant;
  - the freeze after a warp;
  - that re-associating removes the freeze.
  
  Apple's pages don't state the origin. yabai passes `CGDisplayBounds` points straight to the warp ([window_manager.c](https://github.com/koekeishiya/yabai/blob/master/src/window_manager.c)). Manual check 24 is the real gate, and the owner has not hand-checked multiple displays.
- If the freeze is still there with the re-associate call, the fallbacks are `CGEventSource.setLocalEventsSuppressionInterval(0)` or a posted `mouseMoved` event, as AeroSpace's `move-mouse` does. Both are left for later.
- An owner question the Issue doesn't settle: should `koko focus-display` move the pointer too? It is the same "keyboard goes to another display" move. Decision 1 says no, so this run leaves it alone.
