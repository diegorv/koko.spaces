# 07. Give windows admitted together their final accordion frames

**Status:** ready-for-agent
Priority: P2
**Blocked by:** none

## Problem

A settled observation can admit two windows of a seated app at once. Koko calculates the first window's size before placing the second. The final layout pass skips the first window because its restore is already queued. In a 857-point vertical zone with 30-point padding, Koko asks for heights of 857 and 827. The first window can hide the second window's exposed edge.

## Expected behavior

Both windows take their places in the completed stack, in ascending window-key order. Each receives a height of 827 in that fixture. Model visibility, the outstanding request and the frame sent to Accessibility agree. Workspace ownership and keyboard focus continue to follow the app rule and seat decisions in observation order.

## Affected files

`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift`, `Tests/KokoCoreTests/AccordionZoneTests.swift` and `Tests/KokoCoreTests/SeatsTests.swift`. The [discovery](../work/07/discovery.md) specifies the change. The [evidence](../work/07/evidence.md) and [validation design](../work/07/validation.md) document the traced code and proposed regressions.

## Acceptance criteria

- [ ] One observation seats both newcomers in zone 2 of Halves on the MacBook. Vertical and horizontal frames match the numeric expectations in discovery for each key, with one restore per binding in this ordinary-seat case.
- [ ] Window visibility and `unansweredRestore` match each final requested frame. An unchanged follow-up observation at the landed frames emits no further restore.
- [ ] Two in-place switch-rule arrivals use the completed stack and preserve the last eligible ruled window's focus. An away-seated window hidden by a subsequent rule keeps its original restore, announcement and park sequence.
- [ ] Existing behavior for a single arrival, separate observations, unmarked zones, left-alone and grabbed windows, deferred display reassertion, constrained app sizes and Gather remains covered.
- [ ] The future owner sign-off covers the everyday accordion flow. The deterministic reducer test verifies the single-observation regression.

E2E: quick, day-01

## Comments

- 2026-11-30, discovery against `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. Static source inspection established the divergent requests. Runtime manifestation and owner sign-off remain open.
