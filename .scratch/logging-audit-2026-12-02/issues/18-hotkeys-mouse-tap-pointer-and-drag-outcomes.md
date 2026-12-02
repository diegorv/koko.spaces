# 18: Hotkey registration, mouse-tap failures, pointer grabs and every drag drop are written with their outcome

**Status:** needs-triage
**Blocked by:** 05, 10

**What to build:** The hotkey service writes which bindings registered and which the system refused, and the mouse tap writes when macOS disabled it and when it could not be created. The pointer service writes why a grab moved or a drag found no window to arm. Each drop of a dragged window writes one line saying which of its outcomes happened (snapped to a zone, crossed to another display, moved a divider, free placement, stayed, refused) and why.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 18)
Decisions: D1 (the private part reaches the day file in a separate `private` field, printed only with `koko log --private`) and D2 (two always-on tiers) are decided by the owner. D6 (the core reports reasons through engine-side diffs, reason enums on replies and transient `DecisionNotes`, in that order) and D8 (non-Engine code reaches the file through a process-wide `EventLog` sink) are recommended, open at triage.

## Problem and evidence

`HotkeyService` writes `hotkey <kind>` through `engine.eventLog` and nothing else (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:139`). `CarbonHotkeyRegistry`, `LiveMouseTap` and `PointerService` log only fixed error texts through bare `Logger`s (`CarbonHotkeyRegistry.swift:57-58, 90`, `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:58`, `Sources/KokoPlatform/Pointer/PointerService.swift:99`), which never reach a day file. The drag logic lives in the pure core and writes nothing: a drop's outcome is one of eight results or a refusal, and the `pointer` event line is `.debug` and says neither (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:81-133`).

Hotkeys, mouse tap and pointer service. "File" is R when the line needs the routing from Issue 05, Y when it reaches the file as soon as it is written through `EventLog`, and D when it goes to the debug tier only (D2). `LiveMouseTap` and `CarbonHotkeyRegistry` have no Engine, so they take an injected `EventLog` or the shared sink (D8).

| ID | Where | Silent today | Proposed line (public text) | File, volume |
|---|---|---|---|---|
| P1-90 | `LiveMouseTap.swift:83-86` | A tap disabled by timeout or user input is re-enabled silently, and the drag events in between are lost | `mouse tap disabled by <timeout/user input>; re-enabled`, rate-limited | R, rare |
| P1-91 | `LiveMouseTap.swift:42-60`; `PointerService.swift:95-101` | A tap that cannot be created logs fixed text with no reason, in two places | `mouse tap not created (trusted <y/n>)`, `.fault` | R, rare |
| P1-92 | `HotkeyService.swift:98-141`; `CarbonHotkeyRegistry.swift:50-62` | `try?` drops the registry's error. The refusals are kept only for the menu. `registeredBindings` is set to the whole table even when some bindings were refused (`:109`), so the same table is never retried. Carbon logs a key code only | `hotkeys registered <n> refused <k> [<combo> <event> status <s>]` | R, per change |
| P1-93 | `HotkeyService.swift:123-131` | Build-mode bindings that fail are dropped by `compactMap` | `build mode hotkeys registered <n> of <m>` | R, per build mode |
| P1-94 | `Sources/KokoPlatform/Engine/Engine+Settings.swift:259-267`; `HotkeyService.swift:82-111`; `Sources/KokoSpaces/HotkeyRecorder.swift:12-20`; `Sources/KokoSpaces/SettingsWindowView.swift:213-233` | Recording a hotkey unregisters all of them. The outcome and a nil key monitor are unlogged, and a recording left on keeps hotkeys off | `recording hotkey <started/accepted <combo>/refused <reason>/cancelled/ended>`; `key monitor not created` | Y, rare |
| P1-95 | `HotkeyService.swift:137-141` | A press with a nil engine is dropped with no line | `dropped hotkey press: no engine` | R, rare |
| P1-96 | `CarbonHotkeyRegistry.swift:68-101` | The Carbon handler returns `eventNotHandled` for an unreadable event or an unknown id | `carbon hotkey event ignored: <status/unknown id <i>>` | R, rare |
| P1-97 | `HotkeyService.swift:59-61` | `start()` with no engine returns: no hotkeys at all | `hotkeys service not started: no engine`, `.fault` | R, rare |
| P1-98 | `PointerService.swift:215-229` | The grab silently moves to the resized candidate window | `pointer grab moved to window <wid> (resized)` | D, per drag |
| P2-35 | `CarbonHotkeyRegistry.swift:28-62` | Registration success and unregister | Trace | D, per change |
| P2-36 | `PointerService.swift:151-161, 176, 189` | Queued mouse events and stale sessions | Trace | D, per drag |
| P2-37 | `PointerService.swift:185-210` | A drag or up whose frame cannot be read | `drag frame unread window <wid>` | Y, rare |
| P2-91 | `Sources/KokoCore/Drag/WindowUnderCursor.swift:14-31` | The grab is picked among layer-0 windows with no trace | Trace written by `PointerService` after the call, because the function is in `KokoCore` | D, per click |

`P1-97` is written in the report as `hotkey service not started: no engine`. That starts with `hotkey `, which `e2e/src/drivers/kh.ts` (`anyHotkeyLine = /^hotkey \S+/`) and the oracle (`events.ts:39`) read as a press, so the text is `hotkeys service ...` here.

Drag outcomes (core). Pointer events are the one place where a decision changes state with no trace: a snap, a cross, a divider move and a refusal all read `effects 0..N`. The core cannot log (ADR-0002), so these come out as decision notes from Issue 10 (`DecisionNotes`, report section 6.2, layer 3), one line per note. The table gives the public content. Frames, cursor points and display names are private.

| ID | Where | Silent today | Proposed content | Volume |
|---|---|---|---|---|
| P1-99 | `WorkspaceState+Pointer.swift:81-133` | A drop ends in a snap, a cross, a divider move, a free placement, nothing, or a refusal by the seven-condition guard at `:86-91` | `drop <n> window <k> <move/resize> shift <y/n> -> <snapped zone <z> display <d>/crossed free display <d>/stayed: <reason>/dividers moved/free placement/refused: <reason>>` | tens/day |
| P1-100 | `WorkspaceState+Pointer.swift:125-132` | With no arrangement for the configuration the free placement is not recorded (the optional chain at `:126` does nothing), yet the visibility and `acceptedFreePlacement` are set | `.error`: `drop <n> window <k> free placement not recorded: ws <id> has no arrangement for <config>` | rare |
| P1-101 | `WorkspaceState+Pointer.swift:113-117, 150-196`; `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:43-89` | A divider rule skipped (seven reasons) turns a zone member free. Magnet, clamp or unchanged layout and the neighbours restored or left are unrecorded | `divider <n> <edge> zone <z> requested <f> applied <f> <snapped/clamped/unchanged>`; `divider skipped: <reason> -> free` | per resize drop |
| P1-102 | `WorkspaceState+Pointer.swift:13-20, 213-223` | A mouse-down arms nothing (show all, untracked, left alone, parked, no owner, hidden) and the drag that follows does nothing | `drag ignored: <reason> window <k/none>`, on the gesture's first drag event | per ignored drag |
| P1-103 | `WorkspaceState+Pointer.swift:228-255` | The move versus resize decision (resize first, 2 pt tolerance) is never recorded | `drag <n> <armed->moving/armed->resizing> window <k> dx dy dw dh` | per drag |
| P2-90 | `WorkspaceState+Pointer.swift:203-210` | No zones on a display, which is no layout for the configuration | `zones <n> config <id>` as a field of the P1-99 line | per drop |

## Acceptance criteria

- [ ] After a registration pass the file holds one `hotkeys registered <n> refused <k> ...` line. A refused binding appears with its event and the system status, and a `try?` no longer drops the error. The line is `.error` when anything was refused and `.notice` otherwise. A binding with no key code is listed too.
- [ ] Build-mode registration, recording start and end, and a press with no engine each write their line. A recording that is cancelled or refused names the reason.
- [ ] `HotkeyService.start()` with no engine writes the `.fault` line.
- [ ] The tap's disable and re-enable are in the file with the cause. A disable loop writes a bounded number of lines: the first disable is written at once, and more within a minute are counted and written once after it (the rate limit is assumed here, since the report says only "rate-limited"). Creation failure is one `.fault` line carrying the trust state, and the duplicate text in `PointerService.swift:99` is dropped.
- [ ] The pointer service writes the grab switch (debug tier) and `drag frame unread` (file).
- [ ] Every drop of a window that was moving or resizing writes exactly one drop line with one of the outcomes of P1-99 and its reason. A mouse-up after a drag that never left the armed state is not a drop and writes none. A drop with no arrangement writes the P1-100 `.error` line and not a success.
- [ ] A divider drop names each edge, the requested and applied fractions, and whether the magnet, the clamp or the layout limit decided. A skipped divider names its reason and says the member became free.
- [ ] A mouse-down that arms nothing writes `drag ignored` once per gesture and not once per drag event.
- [ ] No frame, point, display name or title is in a public part.
- [ ] The `processed` line, the `hotkey <kind>` line and the oracle's four shapes are unchanged (report section 6.3). No new line starts with `hotkey `.
- [ ] Tests, written first and seen failing: `HotkeyService` with a refusing registry (`Tests/KokoPlatformTests/HotkeyTests.swift`, `EngineHotkeyTests.swift`); pointer reducer notes for each drop outcome (`Tests/KokoCoreTests/DragTrackerTests.swift`), each asserting the note and not the message text.
E2E: quick, zones-01, zones-02

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: `phmp-10` (a mouse-down that sees an empty window list, `PointerService.swift:172-183`) is P1-83 in the report and belongs to Issue 15, not here.
- 2026-12-02: The report does not say whether a key combination in `<combo>` is public or private. This Issue treats it as public, because a key combination is not a name, and triage may move it to the private part.
- 2026-12-02: `LiveMouseTap.handle` is private, so the disable path needs a test seam. Multi-display behavior of the drop lines is not hand-tested.
- 2026-12-02: Whether the drop lines are `drop <n> ...` or `note <n> <slug> ...` follows the line format Issue 10 settles for decision notes. The content of the table is the same either way.
- 2026-12-02: P1-99, P1-100 and P1-103 moved to Issue 25, on the Engine side, read from the drag state before and after. The blocks on 05 and 10 are soft for them, because the Engine already holds both states. Still here: the hotkey, mouse-tap and pointer-grab rows, P1-101's divider reasons and P1-102. Review notes: [validate-17-18-19](../work/mvp-ranking/validate-17-18-19.md).
