# Issue 03 discovery

Builds on Issue 02 (work/02): same Engine, status menu model and fake style. New files unless a line is given.

## Files
- Core: `Trust/AccessibilityTrust.swift` (untrusted, revoked, trusted); `StatusMenu/StatusMenuModel.swift:42` becomes `init(state:trust:isNativeTilingOn:)` with `showsWarning` and two new items (`accessibilityNeeded(detail:)`, `nativeTilingOn`); `Setup/SetupWindowModel.swift` (sections).
- Platform: `Scheduling/{Scheduler, LiveScheduler}` (the injected clock); `Trust/{TrustSource, LiveTrustSource}`; `NativeTiling/{NativeTilingDetector, LiveNativeTilingDetector, DefaultsReader, WindowManagerDefaults}`; `Engine/Service.swift`, `Engine.swift:19-40` gains the trust source, detector, services and HUD, `Engine+Trust.swift` holds the edges and the tip; `HUD/{HUD, LiveHUD}` (Plonk `HUD.swift` trimmed); `Setup/{AccessibilityEntryResetter, TCCAccessibilityEntryResetter}`.
- App: `KokoSpacesApp.swift:14-18` wires the new live pieces; `StatusMenu.swift`, `StatusMenuLabel.swift` render the new rows and glyph; `SetupWindowController.swift`, `SetupWindowView.swift`.
- `THIRD_PARTY_NOTICES.md`: lists the copied files per project, HUD included.
- Tests: core `StatusMenuModelTests` (calls updated, new cases), `SetupWindowModelTests`; platform `EngineTests` (constructor), `EngineTrustTests`, `LiveTrustSourceTests`, `LiveNativeTilingDetectorTests`, `AccessibilityEntryResetterTests`; `Support/` fakes: scheduler, trust source, tiling detector, service, HUD, defaults reader, resetter.

## Plan (one commit per step, test first)
1. Core: trust value, status menu rows, setup window model, with tests.
2. Scheduler + live trust source, tests on the fake scheduler and a private `NotificationCenter`.
3. Native-tiling detector over a fake defaults reader.
4. Engine: services on trust edges, tiling value, HUD tip; Engine tests.
5. Resetter + confirmation guard, test with a fake.
6. Live HUD (Plonk copy) and notices.
7. App: composition root, menu rows, setup window.

## Prior art
`EngineTests` and `StatusMenuModelTests` (sentence names, inline literals, `FakeDisplayProvider`). No earlier scheduler or notification tests.

## Defaults taken
- "Injected clock" is a small `Scheduler` protocol (call after a delay, cancellable); the fake runs due calls on `advance(by:)`, so tests never sleep.
- Trust and tiling sources report through `start(onChange:)`; the live ones observe an injected `NotificationCenter` (distributed one for `com.apple.accessibility.api`, default one for activation), so tests post to a private centre.
- The tip shows on an untrusted-to-trusted change seen while running (also after a re-grant), not when koko launches already trusted; services start in both cases.
- The setup window closes on every grant, even with the tiling section up; the menu's tiling row reopens it. It is not reopened on revocation (the menu says so).
- The launch (display read) still runs while untrusted: it touches no AX.
- Revocation detail: "Windows stay parked until the permission is granted again."
- No `AXIsProcessTrustedWithOptions` prompt: the Issue asks only for the deep link; "Reveal in Finder" covers a missing entry.
- Deep link `x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility` (from memory; the release gate checks it). The resetter runs `/usr/bin/tccutil reset Accessibility <bundle id>` without waiting; agents never run it.

## Found while building
- The setup window is sized to fit both sections, so "opens at its tiling section" means the same window with the tiling section in view; there is no scroll position to set.
- The window follows trust through `Observations` (macOS 26) in a stored, cancelled task (SW-11).
- `resetEntry()` has one call site, `AccessibilityEntryResetter.swift:15`, after `guard confirm()`; the view's only caller is `resetEntryAfterConfirming` behind an `NSAlert`.

## Risks
- Distributed notifications are assumed to arrive on the main thread (observer queue `.main`).
- The setup window, glyph, HUD and deep link are hand checks (SW-24).
