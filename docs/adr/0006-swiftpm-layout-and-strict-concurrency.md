# 6. One SwiftPM package with a pure core, a platform layer and a thin app, in Swift 6 strict mode

Status: accepted

## Context

Plonk put everything in one executable target, so there was no seam between pure logic and AppKit, and it ran in Swift 5 mode. AeroSpace keeps logic in libraries and a one-file executable. koko needs headless `swift test` runs for relay-lite agents, AX work off the main thread, and compile-time protection against data races for a developer new to Swift.

## Decision

Use a single SwiftPM package. The original target layout groups code by what it needs from macOS.

- `KokoCore` owns the pure model and reducer, zone and parking geometry, eligibility rules and runtime-state codec. It uses Foundation and CoreGraphics value types. Lint rejects AppKit, SwiftUI, Cocoa, Carbon, ApplicationServices and ServiceManagement imports. [Lint script](../../scripts/lint.sh)
- `CKokoPrivate` provides the C declaration for `_AXUIElementGetWindow`.
- `KokoPlatform` owns Accessibility, the CoreGraphics window list, displays, event taps, Carbon hotkeys, overlay panels and the Engine.
- `KokoSpaces` composes the app and presents its menu and build-mode panel.
- The core and platform test targets use Swift Testing.

Every Swift target uses Swift 6 language mode with `NonisolatedNonsendingByDefault`. Only the app target sets `defaultIsolation(MainActor.self)`. [Package manifest](../../Package.swift)

## Consequences

- Swift checks actor isolation and flags unsafe transfers across concurrency boundaries at compile time.
- Core tests run without windows or Accessibility permission.
- Xcode can open the package for debugging. For local installation, the bundle script assembles the app and its `Info.plist`. The installer signs it with a certificate and requires a stable signing identity to preserve the Accessibility grant across builds. [Bundle script](../../scripts/bundle.sh) · [Installer](../../scripts/install.sh)

## Subsequent implementation

The package now also builds the `koko` executable from `KokoCLI`. It shares `KokoCore` and `KokoPlatform` with the app and ships inside the app bundle. [ADR-0013](0013-cli-over-a-per-user-socket.md)

CI selects checks by changed paths. The Swift job builds, lints and runs the Swift tests. The Bun job runs the end-to-end harness’s unit tests and type-checks the harness. [CI workflow](../../.github/workflows/ci.yml)

The nightly and tagged release workflows share the `build-signed-app` action. It calls the bundle script, signs the bundled CLI and app with Developer ID, notarizes the app, then packages, signs and notarizes the disk image. [Nightly workflow](../../.github/workflows/nightly.yml) · [Release workflow](../../.github/workflows/release.yml) · [Signing action](../../.github/actions/build-signed-app/action.yml)
