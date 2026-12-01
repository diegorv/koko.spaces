# 03: The focus border's ordering goes through a seam, and koko's own focus re-orders it

**What to build:** The border service on `main` (e908484b, the Issue 05 draft) becomes the one `../spec.md` designs, except for Issue 04's event triggers. The owner sees two changes. After every focus koko makes, the border is whole at once instead of up to 250 ms later: a switch, a send, a zone cycle, `koko focus`, the sibling branch of an activation, bringing a window into the active workspace, and a focus of the already-focused window. And koko becoming active (the Settings or setup window, a confirmation, the "activate koko" effect) re-orders the border below its window. Everything else is structure that makes the border testable without a desk: the ordering seam, the panel's configuration, the tests and the docs. See `../spec.md`, "What is on `main`", "The border panel", "Re-ordering without a change of state", "Docs updated with the level change", "Multiple displays, per behaviour" and "Testing Decisions" 3 and 4.

- **The ordering seam.**
  - Today `place()` (`Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:89-99`) calls AppKit directly. It reads the on-screen order with `NSWindow.windowNumbers(options: [.allApplications])` (`:91`), hides the panel with `orderOut` while its target id is missing (`:94`, only if `panel.isVisible`), and orders it with `panel.order(.below, relativeTo:)` (`:98`). `draw` (`:117`) and `stop` (`:107`) also call `orderOut` directly.
  - One small protocol is injected into `FocusBorder`'s init. It has three calls: order the panel directly below a window id, remove the panel, and read the on-screen order (window ids, front to back). It takes window ids, never another app's `NSWindow`.
  - The production type wraps exactly those AppKit calls. `FocusBorder()` with no argument uses it, so the composition root (`Sources/KokoSpaces/KokoSpacesApp.swift:53`) does not change.
  - Every order and every removal goes through the seam, including `draw`'s no-border path and `stop`. The `panel.isVisible` guard moves to the production side, or a test's never-shown panel would never ask for removal.
  - The check that skips an order while the panel already sits directly below its target (`:97`) stays, and reads the order through the seam. It is Issue 00's answer to flicker from repeated orders (E2).
- **The panel's configuration** moves from the service's init (`FocusBorder.swift:37-52`) into `FocusBorderPanel` (`Sources/KokoPlatform/ZoneOverlay/FocusBorderPanel.swift:9-13`): the borderless non-activating style, the normal level, `[.transient, .ignoresCycle]`, ignoring mouse events, no shadow, not opaque on a clear background, not released when closed. The service keeps only its content view and layer. The constructor `Tests/KokoPlatformTests/FocusBorderTests.swift:34-35` uses keeps compiling.
- **The restack counter.**
  - The Engine (`@Observable`, `Sources/KokoPlatform/Engine/Engine.swift:25-26`) keeps a counter that is observed (not `@ObservationIgnored`). It is not part of `state`, never reaches the runtime state file, and starts at 0 on each launch.
  - `FocusBorder`'s `Drawing` (`FocusBorder.swift:14-17`) gains the counter, read in the observation at `:60-64`. A bump is then a new drawing even when the model and the style did not change, so `draw` runs and calls `place()`.
- **Bumped when koko's own focus completes (G1).**
  - `EffectDispatcher` gains a completion callback. It runs each time a `.focus` effect finishes, where `completedFocusCount` is counted: in the `defer` at `Sources/KokoPlatform/Engine/EffectDispatcher.swift:243-248`, so after a failed focus too. It is passed in like `reparkCapped` (`:64`, init at `:66-79`), and the Engine's callback bumps the counter.
  - Pitfall: the Engine builds the dispatcher inside its own init (`Engine.swift:232-234`), before `self` can be captured, so the callback has to be wired after that.
  - There is no delay. In E2, after a programmatic raise (the stand-in for koko's focus effect), the order made right after held within 50 ms.
- **Bumped when koko becomes active.** Owner decision of 2026-12-01. E8 could not confirm whether koko's own activation moves the panel, and the re-order is cheap either way.
  - Every path that activates koko calls `NSApp.activate()`: the Settings window (`Sources/KokoSpaces/SettingsWindowController.swift:35`), the setup window (`Sources/KokoSpaces/SetupWindowController.swift:47`), the three confirmations (`Sources/KokoSpaces/DeleteConfirmation.swift:22`, `Sources/KokoSpaces/TemplateOverwriteConfirmation.swift:16`, `Sources/KokoSpaces/VariantDeleteConfirmation.swift:18`) and the `.activateKoko` effect (`Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:100-101`).
  - One hook covers all of them. The Engine gains one package entry point that bumps the counter. `LiveObservationTriggers` calls it on `NSApplication.didBecomeActiveNotification`, observed beside its workspace observers (`Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:46-63`). `Sources/KokoPlatform/Trust/LiveTrustSource.swift:55-56` already observes that notification.
  - An activation macOS refuses posts nothing and needs no re-order. In E8 the probe's own window came to the front without its app activating, and the ring stayed in place.
- **The 250 ms timer stays.** The `checking` task (`FocusBorder.swift:70-75`) still puts the border back after a click or ⌘Tab raise, and still hides it when its window leaves the screen. Issue 04 removes it once the activation and mouse-up triggers replace it. Removing it here would leave a thin border after every click and ⌘Tab on `main` between 03 and 04. The timer calls `place()`, so it goes through the seam too. No test may pass because of it, so a test must be able to start the service without the timer, for example through an optional period in the init that Issue 04 removes along with the timer.
- **Docs.**
  - `docs/spec/focus-border.md`:
    - "The border never gets in the way" (`:135-141`): the border is a click-through, non-activating panel at the normal level (CG layer 0). It sits in the window stack directly below the window it outlines, fully outside its edge, so windows in front of that window, and its own child windows and popups, are in front of the border. It is re-ordered after every new drawing, after koko's own focus, after koko becomes active and by the 250 ms check. It is hidden while its window is not on screen. The drag tracker skips it by its window id, and eligibility never manages a koko window.
    - "Look of the border" (`:127-133`): the stroke lies fully outside the window's edge, with an inner corner radius of 12. It covers the neighbouring zone's edge by the full width. A side touching a display edge does not show on that display.
    - Fixed values (`:184-186`): the rows for the radius, the level (`.normal`, CG layer 0, ordered below the window) and the outset (the whole width), plus a row for the 250 ms check.
    - Open points (`:196-199`): rewritten from Issue 00. The panel's configuration is now tested. Spaces: the panel does not join all Spaces, and it is hidden while its window is on another Space (E4, E5). Mission Control showed no ring (E4). Stage Manager was not tried. The display spill is now the whole width. Whether it sits below Spotlight is moot, since every floating window is above it.
    - Not covered (`:167`): the entry on activating a parked member says the stale border lasts "until the next focus change". The stale-focus re-check found it lasts about one scan (`../evaluation.md`, section 6, H7). Re-read that path (`Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `ActivatedTests`), then correct the sentence to what it shows.
    - Not covered (`:168`): "outer half" becomes the whole width.
    - Multiple displays (`:172-177`):
      - `:172`: "its outer half shows on the MacBook" becomes the whole width.
      - `:174` gets the whole-width outset, the current `FocusBorderTests` names and their frames.
      - `:176` (`canJoinAllSpaces`) is replaced.
      - A bullet on the ordering, per the E6 bullet under Multiple displays below.
    - Every `FocusBorder.swift` line in the Evidence lines (`:13`, `:29`, `:117`, `:133`, `:141`, `:157`) points at the right lines after this Issue, and evidence for the panel's configuration points at `FocusBorderPanel.swift`.
    - Every `FocusBorderModel.swift` line (`:37` to `:125`) and the `WindowUnderCursor.swift` lines at `:91` and `:141` point at the current code: e908484b shifted them. The `PointerService.swift` lines at `:91` are Issue 04's, whose change shifts them again.
  - `docs/spec/zone-resize.md`, "koko's own panels are never grabbed": Issue 01 rewrote it. This Issue only re-points its `FocusBorder.swift` evidence after the configuration moves into `FocusBorderPanel`.
  - `docs/spec/switching-and-show-all.md:236`: its `FocusBorderModel.swift:15` points at the current line (e908484b shifted it).
  - `docs/spec/displays.md:340` and its evidence at `:69`: the same whole-width outset and frames as the focus-border spec.
  - `docs/manual-checks.md`: one check in the house format (`:3-38`) for the border in the window stack, also run on each macOS major:
    - a free window over the edge of the focused zoned window covers the border;
    - a Chrome bubble and the omnibox popup cover it;
    - opening Settings does not bring it to the front;
    - it is whole right after a workspace switch and a zone cycle;
    - dragging and resizing the focused window, including from just outside its edge, still work;
    - on each macOS major: AppKit's window number still equals the CG window id. The window directly behind the outlined one in the CG window list is koko's border. That is undocumented (spec, "No new ADR"). ADR-0004 (`docs/adr/0004-private-axuielementgetwindow-for-identity.md:17`) mentions a "verify on each macOS major" item, but `docs/manual-checks.md` has none today, so this check stands alone. It is the only "each macOS major" item this feature adds; no other Issue adds one.
  - Doc comments:
    - `Sources/KokoCore/Drag/FocusBorderModel.swift:9-10` says "ordered directly above". It should say below.
    - `FocusBorder.swift:78` says "nil before it was first shown". The panel is created with `defer: false`, and E2 logged the same number before and after the first show: the comment says the panel has its number from creation.
    - `FocusBorderPanel`'s comment covers the configuration it now holds.
- **Multiple displays.**
  - The new tests use one display.
  - E6 hand-checked the ordering and the frame in arrangement B of `docs/manual-checks.md` (the AW2724HF main, the MacBook directly below it; the owner's local log `../probes/logs/e6-20261201-183000.log` puts the MacBook at AppKit (228, -956)). The probe and Issue 00's table call that layout arrangement A; the spec uses the manual checks' name.
  - E1 to E5, E7 and E8 ran on the AW2724HF as main display with the MacBook to its left, which is neither arrangement. No experiment ran on the MacBook's screen.
  - ⌘Tab and a click inside the target were not measured in arrangement B.
  - Arrangement A and three displays are not checked.
  - The restack counter is not hand-checked on the second display.
- **Why these E2E scenarios.**
  - build-01 and displays-01 find the border through `shownBorders` and `borderProblems` (`e2e/scenarios/fixtures.ts:1065-1079`, made layer-free by Issue 02).
  - zones-01 and zones-02 drag and resize the focused zoned window with the border directly behind it.
  - full also runs day-01's c14, which checks the border after each zone cycle (`e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts:730`), koko's own focus effect.
  - None of them checks the stacking itself. That is the manual check.

Not in this Issue (Issue 04): the re-order after an activation that changes no state (G2), with its delayed second order about 100 ms later (G3), the re-order on every mouse-up (G5), and removing the 250 ms timer. Until 04 lands, a click or ⌘Tab that raises the outlined window leaves gaps in the ring for up to 250 ms.

**Files:** Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift,Sources/KokoPlatform/ZoneOverlay/FocusBorderPanel.swift,Sources/KokoPlatform/ZoneOverlay/FocusBorderOrdering.swift,Sources/KokoPlatform/Engine/Engine.swift,Sources/KokoPlatform/Engine/EffectDispatcher.swift,Sources/KokoPlatform/Observing/LiveObservationTriggers.swift,Sources/KokoCore/Drag/FocusBorderModel.swift,Sources/KokoSpaces/KokoSpacesApp.swift,Tests/KokoPlatformTests/,docs/spec/focus-border.md,docs/spec/zone-resize.md,docs/spec/displays.md,docs/spec/switching-and-show-all.md,docs/manual-checks.md

**Blocked by:** 01, 02

Why: 01 rewrites the zone-resize paragraph (`docs/spec/zone-resize.md:136`) whose `FocusBorder.swift` evidence this Issue re-points, and adds the Engine tests the focus-border spec's "never gets in the way" cites for the drag-tracker skip. 02 makes the e2e harness and the smoke scripts find the border at layer 0; without it the live E2E line below fails on `main` today.

**Status:** ready-for-agent

- [ ] Border service tests through a fake ordering seam, written first and seen failing. The fake applies each order and removal to its own front-to-back list, as the window server would. A small helper waits for a draw, because no test drives the service's observation loop today. The Engine runs on the existing fakes, as in `EngineObservingTests`, and the 250 ms timer is off. The tests:
  - a drawing with an id asks to order below that id;
  - a nil model asks for removal, and a bump while nothing is outlined asks for removal again (the production side skips it while the panel is not visible);
  - a changed id at the same frame asks to order below the new id;
  - an id missing from the on-screen order asks for removal, and once the id is back, a bump asks to order below it again;
  - after the fake raises the target in front of the panel, a bump with an unchanged model asks to order below it again;
  - a bump while the panel is still directly below its target asks nothing.
- [ ] A test on a constructed `FocusBorderPanel` that is never shown: it is at the normal level, with exactly `[.transient, .ignoresCycle]`, ignores mouse events, has no shadow and has the non-activating style.
- [ ] Engine tests with fakes, written first and seen failing:
  - a completed focus effect bumps the restack counter exactly once (prior art: `EngineEffectsTests`);
  - koko becoming active bumps it exactly once;
  - neither bump writes the runtime state file (`FakeRuntimeStateFile.writeCount`) or changes `state`.
- [ ] Every order and removal of the panel goes through the seam. `FocusBorder()` still builds the production one, and the 250 ms timer still runs in the app.
- [ ] The existing `FocusBorderTests`, `FocusBorderModelTests`, `WindowUnderCursorTests` and `EnginePointerTests` pass unchanged. `swift build --build-tests`, `scripts/lint.sh` and `swift test` pass.
- [ ] `docs/spec/focus-border.md`, `docs/spec/zone-resize.md`, `docs/spec/displays.md`, `docs/spec/switching-and-show-all.md`, `docs/manual-checks.md` and the doc comments are updated as listed above, including the H7 sentence at `focus-border.md:167`, corrected after re-reading its path.
- [ ] No sentence in `docs/spec/` says that koko's own border floats above normal windows, is centred on the window's edge, is outset by half the width or joins all Spaces.
- [ ] Every `FocusBorder.swift`, `FocusBorderPanel.swift` and `FocusBorderModel.swift` line reference in `docs/spec/` points at the lines it names.
- [ ] `docs/spec/focus-border.md` states the multi-display status per behaviour, as listed under Multiple displays above.

E2E: full, build-01, displays-01, zones-01, zones-02

## Manual checks

- After install, the `docs/manual-checks.md` check this Issue adds, once on the MacBook: a free window and a Chrome bubble over the edge cover the border, opening Settings does not bring it to the front, it is whole right after a workspace switch and a zone cycle, and dragging and resizing the focused window still work.

## Comments
