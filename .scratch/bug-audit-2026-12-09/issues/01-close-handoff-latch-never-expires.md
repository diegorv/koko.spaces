# A close handoff that koko's refused activation never ends keeps swallowing activations of the parked window

**Status:** needs-triage
**Blocked by:** none

## What happens
Window A of an app is shown and focused on workspace 1, with no other window there; window B of the same app is parked on workspace 2. Closing A (⌘W) arms `closedFocus` (Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:346-348). macOS hands the app's focus to B, and `.activated(app, B)` takes the handoff branch (Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:81-89), which, with nothing else to focus on workspace 1, emits `.activateKoko`. When macOS refuses koko's activation (docs/spec/menu-bar-and-login.md, Sources/KokoCore/Events/Effect.swift), no event changes `focusedWindow`, so `closedFocus` stays armed: nothing in the live state clears it. Every later activation of B (Dock click, the app's own focus change) takes the handoff branch again, and the desk never shows workspace 2. The owner has to switch with the workspace hotkey to get B back.

## Why it was not fixed in the 2026-12-09 audit
A core test reproduces it: close the focused window, `.activated(app, B)` (expect `.activateKoko`), then `.activated(app, B)` again with no koko activation between; the desk stays on workspace 1 instead of showing workspace 2. Clearing `closedFocus` after the handoff branch has served once fixes that test but breaks `the app's focus handed to a parked window around the scan that sees its focused window closed switches nothing` (Tests/KokoCoreTests/ActivatedTests.swift:605-628), which pins the opposite outcome for the identical event sequence from the identical state. The core cannot tell the two apart: the difference is whether macOS accepted `activateKoko()`, which the platform does not report today.

## Direction
The Engine would need to learn whether koko actually became active after `.activateKoko` (or after a bounded wait) and, if not, send the core an event that ends the handoff, keeping ActivatedTests.swift:605-628 green.

## Comments
