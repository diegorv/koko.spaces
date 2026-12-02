# 1. Native Swift, not Tauri

Status: accepted

## Context

The user's first proof of concept was a TypeScript/Tauri app that drove AeroSpace from outside. The core of koko.spaces is not a UI: it is the Accessibility API (reading and moving other apps' windows), global mouse events for drag-to-zone, click-through overlay panels, Carbon hotkeys and a private CoreGraphics call. All of these are C and Objective-C APIs that a web stack can reach only through a native bridge, which would then hold all the hard code anyway. The user knows TypeScript and Rust but has never written Swift.

## Decision

Write the app in Swift and use AppKit and SwiftUI directly. The TypeScript/Tauri proof of concept supplied the requirements and lessons for the native implementation; no code was carried over. The shipped app has no Rust, web view or JavaScript runtime. The TypeScript under `e2e/` is a test harness and is not bundled.

## Consequences

- The menu-bar app runs as one Swift process; the `koko` CLI is a separate executable (see Later implementation). SwiftPM builds the project, and Swift Testing runs the tests.
- Window code can be copied from MIT-licensed Swift projects such as Plonk and AeroSpace under the [attribution rules](0008-copy-mit-code-with-attribution.md).
- The user learns Swift through this codebase, so code must be idiomatic and the [Swift rules](../swift.md) apply to every ticket.
- macOS only, permanently. Accepted: the product is a macOS window manager.

## Later implementation

The menu-bar app (`KokoSpaces`) manages the windows. SwiftPM also builds `koko` from the separate `KokoCLI` executable target. Commands that control the running app reach it over a per-user Unix socket. [Package manifest](../../Package.swift) · [CLI decision](0013-cli-over-a-per-user-socket.md)

The `CKokoPrivate` target exposes the C declaration Swift uses to obtain a window ID from an Accessibility element. [Header](../../Sources/CKokoPrivate/include/CKokoPrivate.h) · [Window identity decision](0004-private-axuielementgetwindow-for-identity.md)
