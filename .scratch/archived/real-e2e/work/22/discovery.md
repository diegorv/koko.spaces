# 22 discovery: kh's edge drag refuses no_resize when a neighbour owns the edge

The move half (`windowFollows`, 6277a4f) held in probe run 1c; only the edge half is left (the Issue's 2026-11-25 comment).

## What the evidence says

- P14 (run 1c): window 1 at (-242,-996,960,929), right edge 718; the drag presses at 716 (2 pt inside). Window 2 is flush at about 718 and was zoned last, so it is focused and in front (koko's border, layer 3, is on it at x 716). Window 1's frame never moved over steps 1–3.
- koko's own model says a press up to 6 pt outside a window's bounds may resize it (`DragTuning.resizeMargin`, `Sources/KokoCore/Drag/WindowUnderCursor.swift:9-25`). 716 is 2 pt outside window 2's left edge, so window 2's resize area, in front, likely takes the press. kh's CG hit test (`topWindow`) sees only frames, so it calls 716 window 1's.
- Not verified live: the owner was at the Mac during this build (HID idle under 1 s), so no drag was posted. The run's `near` frames will tell.

## Files that change

- `e2e/native/kh/DragPlan.swift:110-113`: `resizeMargin` (6, koko's), `edgeNeighbours` (layer-0 windows other than the target whose frame grown by the margin holds the point) and `neighbourInFront` (the first of them before the target in the on-screen, front-to-back list). Pure.
- `e2e/native/kh/Mouse.swift:61-99,116-133`: an edge drag refuses `neighbour_in_front` before the mouse-down (no press at all); each timeline step of an edge drag records `near` (the neighbours' frames, from the list the step already reads); `no_resize` carries the neighbours' start frames.
- `e2e/native/kh/SelfTest.swift`: rows from run 1c's P14 geometry (flush window 2 in front refuses, behind passes, a window 7 pt away is no neighbour, layer 3 border and the target itself are not neighbours, target missing from the list puts every neighbour in front).
- `e2e/src/drivers/kh-types.ts:63`: `KhDrag` timeline entries gain `near?`.
- `e2e/src/probe/probes/p14-drag-pacing-near-divider.ts:46-51`: a `dividerDrag` helper focuses window 1 (`kh.focus`, which raises it) before each edge drag; `records` says so.
- `e2e/src/probe/probe-bodies.test.ts`: P14's divider drag focuses window 1 before the edge drag.

## Plan

1. Selftest rows (red: the functions do not exist), then the pure functions → `bun run e2e:build`, `bun test src/drivers/kh.test.ts` (runs selftest through the binary).
2. Mouse.swift wiring → typecheck (swift build + lint, `bun run typecheck`).
3. P14 test (red), helper → `bun test src/probe/probe-bodies.test.ts`.

## Defaults taken

- The grab point stays 2 pt inside window 1's edge; the target is brought in front instead of moving the point past window 2's area, because whether window 1's own resize area reaches 6+ pt inside is unknown.
- kh refuses rather than raising the target itself: kh's inputs stay explicit, and zones-01/02 (Issues 10, 12) get the same message.
- A neighbour behind the target is recorded but not refused.

## Risks

- If window 1's resize area does not reach 2 pt inside on macOS 26, P14 still refuses `no_resize`, now with window 2's frames recorded to show it. Needs the probe run (P14, X5) on the owner's Mac.
