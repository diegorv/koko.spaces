# 1. Native Swift, not Tauri

Status: accepted

## Context

The user's first proof of concept was a TypeScript/Tauri app that drove AeroSpace from outside. The core of koko.spaces is not a UI: it is the Accessibility API (reading and moving other apps' windows), global mouse events for drag-to-zone, click-through overlay panels, Carbon hotkeys and a private CoreGraphics call. All of these are C and Objective-C APIs that a web stack can reach only through a native bridge, which would then hold all the hard code anyway. The user knows TypeScript and Rust but has never written Swift.

## Decision

koko.spaces is 100% Swift, using AppKit and SwiftUI directly. The TypeScript/Tauri PoC is a source of requirements and lessons only; no code is carried over. There is no Rust, no web view and no second runtime.

## Consequences

- One language, one process, one build tool (SwiftPM), and one test runner (Swift Testing).
- Window code can be copied from proven MIT Swift projects (Plonk, AeroSpace; see ADR-0008).
- The user learns Swift through this codebase, so code must be idiomatic and the rules in `docs/swift.md` apply to every ticket.
- macOS only, permanently. Accepted: the product is a macOS window manager.
