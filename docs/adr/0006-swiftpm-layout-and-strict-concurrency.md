# 6. One SwiftPM package with a pure core, a platform layer and a thin app, in Swift 6 strict mode

Status: accepted

## Context

Plonk put everything in one executable target, so there was no seam between pure logic and AppKit, and it ran in Swift 5 mode. AeroSpace keeps logic in libraries and a one-file executable. koko needs headless `swift test` runs for relay-lite agents, AX work off the main thread, and compile-time protection against data races for a developer new to Swift.

## Decision

A single SwiftPM package, no Xcode project:
- `KokoCore`: the pure model and reducer, zone geometry, parking geometry, eligibility rules, runtime-state codec. Foundation and CoreGraphics value types only; a lint check fails on any AppKit, SwiftUI, ApplicationServices or ServiceManagement import.
- `CKokoPrivate`: the C header declaring `_AXUIElementGetWindow`.
- `KokoPlatform`: Accessibility, CoreGraphics window list, displays, event tap, Carbon hotkeys, overlay panels, the Engine.
- `KokoSpaces`: the thin executable (composition root, menu, build-mode panel), with `defaultIsolation(MainActor.self)`.
- Test targets for core and platform, using Swift Testing.

Swift 6 language mode on every target, with `NonisolatedNonsendingByDefault`. A script assembles, signs (never ad hoc) and installs the `.app`; it is never part of automated checks.

## Consequences

- Data races are compile errors from the first ticket.
- Most tests run in milliseconds with no permission and no windows.
- Bundling, Info.plist and signing are handled by script, not Xcode; Xcode can still open the package for debugging.
