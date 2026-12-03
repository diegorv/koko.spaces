# 19: The overlay, focus border, HUD, bar snapshot, debug probes and every service write why they hid, failed, started or stopped

**Status:** wontfix
**Blocked by:** 05, 06

**What to build:** The zone overlay and the focus border write why they are hidden when they should be showing, as a closed reason on a transition and not on every redraw. The HUD writes a breadcrumb before it sizes its view, so a crash in the sizing code leaves the announce that caused it, and each announce carries a reason code on a separate line. The debug probes, the bar snapshot path, the native-tiling reading and each service's start and stop are written.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 19)
Decisions: D1 (the private part reaches the day file in a separate `private` field, printed only with `koko log --private`) and D2 (two always-on tiers, `events-*.jsonl` and `debug-*.jsonl`) are decided by the owner. D8 (non-Engine code reaches the file through a process-wide `EventLog` sink) and D11 (the `announce on <screen>` display name stays public because the oracle parses it, recorded in SW-28 as an exception) are recommended, open at triage.

## Problem and evidence

The slice has one log call, `announce on <screen>` at `Sources/KokoPlatform/HUD/LiveHUD.swift:52`. The two overlay panels, the status-menu observers, the bar snapshot file and the Debug probes are silent, and no service writes when it starts or stops (the only trace is the Engine's `Accessibility granted; services start` in the unified log, `Sources/KokoPlatform/Engine/Engine+Trust.swift:20, 28`). The owner needed six agents and two probes to explain a border that crossed other windows (`.scratch/focus-border-crossing/findings.md`), because the border, the overlay and the HUD give no reason when they hide.

`Observations` yields on every change of anything its closure reads, and `FocusBorder.place()` runs every 250 ms (`Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:70-75`). `ZoneOverlay.draw` runs on every state change, so on every mouse move of a drag. Every line below that is not a trace is written when the reason changes, and never per redraw or per timer tick.

New lines are category `events` and `.notice` unless the row says otherwise. "File" is Y when the line reaches the day file as soon as it is written through `EventLog`, R when it needs the routing from Issue 05, and D when it is debug tier only.

| ID | Where | Silent today | Proposed line (public text) | File, volume |
|---|---|---|---|---|
| P1-104 | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:64-73` | The overlay hides when its panel cannot be placed: no engine, no panel frame (the display is not in the state, or the zones lie off it), or no screens. The empty model, which is the normal hidden state, takes the same path | `zone overlay hidden: <no engine/no panel frame/no screens>`, per transition, and only when the model names a display and has zones | R, rare |
| P1-105 | `FocusBorder.swift:89-96`, `:110-119`; `Sources/KokoCore/Drag/FocusBorderModel.swift:18-31` | The border hides for each condition of the model's guard (`FocusBorderModel.swift:19-25`, which the report counts as nine reasons, all returning `frame: nil`), a missing frame or id, no style, or `NSWindow.windowNumbers` returning nil (`:90-92`, retried every 250 ms in silence) | `focus border hidden: <reason>` on change; `windowNumbers unreadable`, a notice | D for the reasons, R for the notice, per focus change |
| P1-106 | `LiveHUD.swift:42-53` | The `announce on` line is written after the `NSHostingView` sizing that has already crashed koko once (the comment at `:36-41`), so the announce that crashed it leaves nothing | `announce start`, a breadcrumb before the sizing. Not `announce on ...` | Y, per announce |
| P1-107 | `Sources/KokoPlatform/Debug/DebugProbes.swift:50-135` | Probes have no logger. A failure shows only on the HUD. The hotkey probe registers a bare Esc and a refused registration shows only a status. `CancellationError` is swallowed (`:131-134`) | `probe <name> <started/moved/failed AXError <c>/ended>` | Y, rare |
| P1-108 | `Sources/KokoCore/Events/Effect.swift:28`; `LiveHUD.swift:52` | The HUD text is the only record of most refusals, and it is private. The day file holds `announce on AW2724HF` and nothing that says which refusal was shown | A closed reason code on `Effect.announce`, and a separate line `announce reason <code>`, never glued to `announce on` | Y, per announce |
| P2-02 | `Sources/KokoPlatform/Engine/Engine+Revision.swift:16-23`; `Sources/KokoCore/ReadModel/ReadModel.swift:449-489` | Why the revision moved | `revision <r> by <event/settings/titles>` | D, per change |
| P2-03 | `Sources/KokoPlatform/Engine/Engine.swift:247-248`, `:345-357` | The loop's start and end | `engine loop <started/ended>` | Y, 1/run |
| P2-04 | `Sources/KokoPlatform/Engine/Service.swift`; `Engine+Trust.swift:21, 29`; `Engine+Observing.swift:119-136`; `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:48-56`; the `start`/`stop` of `LiveObservationTriggers`, `HotkeyService`, `PointerService`, `FocusBorder`, `ZoneOverlay` and `EffectDispatcher` | Services start and stop unnamed | `service <name> <started/stopped>` | Y, per trust change |
| P2-05 | `Engine.swift:256`; `Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift:31-50` | The native-tiling reading, with an absent key counted as on (`?? true`, `:32`) | `native tiling <on/off/unknown>`, written on change | Y, rare |
| P2-38 | `LiveHUD.swift:31-34, 57` | A HUD message replaced by a newer one before it faded | `announce replaced` | D, per announce |
| P2-39 | `LiveHUD.swift:51-53`, `:88-95` | The HUD finds no screen. Today the line reads `announce on no screen` at notice, so the gap is the level and the way the screen was chosen (pointer, main fallback, none) | The no-screen case at `.error` with the same text, so the oracle still parses it. The way the screen was chosen is a debug-tier trace | Y, rare |
| P2-40 | `FocusBorder.swift:93-96`, `:120-127` | The border target is not on screen; the draw | Trace | D, per focus |
| P2-41 | `ZoneOverlay.swift:89-125` | The overlay shown and hidden | Trace | D, per drag |
| P2-42 | `Sources/KokoPlatform/Debug/OptionKeyAtMenuOpen.swift:29-36` | The menu-tracking observers | Trace | D, per menu |
| P2-43 | `Sources/KokoPlatform/BarSnapshot/LiveBarSnapshotFile.swift:14-16` | Which folder the snapshot goes to, and whether the bundle id was the fixed fallback | `bar snapshot path <ok/fallback>`, once; the path private | Y, 1/run |

P2-04 covers the `Service` conformers and the accessibility worker. The command socket's `listening` and `stopped listening` lines are routed by Issue 05 (P1-04) with their text kept, and Issue 16 adds its failures, so this Issue does not repeat them. The first trusted reading (P1-26) belongs to Issue 12.

P1-108 leaves the `announce on <screen>` line as it is: its regex is anchored (`^announce on (.+?)(?:: .*)?$`, `e2e/src/oracles/events.ts:40`) and the screen name stays public (D11).

## Acceptance criteria

- [ ] The overlay writes one `zone overlay hidden: <reason>` line when it enters a refused state with a model that names a display and zones, and none for the empty model and none on every redraw. The line is written again only after it has drawn and failed again.
- [ ] `FocusBorderModel` reports its hidden state as a closed reason, with one value for each condition of its guard (`FocusBorderModel.swift:19-25`), and `FocusBorder` writes the reason when it changes, in the debug tier. `windowNumbers unreadable` is written once per run of failures, not every 250 ms.
- [ ] The announce breadcrumb is written before the `NSHostingView` is created and sized. `announce on <screen>` keeps its text, its place after the panel is placed and its public screen name. The reason code is on its own line, and no line has both.
- [ ] Every probe writes its start and its end, and a refused hotkey registration, a mouse tap that was not created, a failed move (with the `AXError` code) and a swallowed `CancellationError` write their own `.error` line.
- [ ] Every service in P2-04 writes `service <name> started` and `service <name> stopped` on each trust change, with a fixed name, and the engine loop writes its start and end.
- [ ] Native tiling is written when its reading changes, with `unknown` when the defaults key is absent.
- [ ] Debug-tier rows write nothing to the `events-*.jsonl` file. The `.error` and notice rows do.
- [ ] The `processed` line, `announce on <screen>` and the oracle's four shapes are unchanged (report section 6.3). No new line starts with `announce on`.
- [ ] Tests, written first and seen failing: model tests for the hidden reasons (`Tests/KokoCoreTests/FocusBorderModelTests.swift`, `ZoneOverlayModelTests.swift`).
E2E: quick, zones-02

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: P2-39 is reworded from the report. The report proposes a new line `announce with no screen`. `EventLogLine.announced(on: nil)` already writes `announce on no screen` (`Sources/KokoPlatform/Engine/EventLogLine.swift:77-79`), so a second line would repeat it. The work file's proposal (raise the level, keep the text) is used instead.
- 2026-12-02: No test file exists for `LiveHUD`, `ZoneOverlay` or `FocusBorder` as views. The breadcrumb order and the transition gating are checked through whatever seam the implementation adds, by reading the code, and by the E2E run.
- 2026-12-02: `Effect.announce(String)` is used at many core sites. Giving it a reason code touches each of them, and the slugs should reuse the refusal reasons of Issues 10 and 11 where one exists. Triage may split P1-108 off.
- 2026-12-02: Multi-display behavior of the overlay and border lines is not hand-tested.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). Its one row worth keeping, P2-05 (`native tiling on` or `off`), moved to Issue 29. The HUD text is the private part of `announce on` since Issue 22; probe failures go through the HUD, and the hotkey registry and the mouse tap write their own error lines; the trust, launch, quit and bar-snapshot lines reach the file. Issue 26's stacking line shows koko's own windows with their layer, which answers B13. The HUD breadcrumb would not survive a crash: the writer is asynchronous, and the `announce on` line came before B14's crash anyway. Crash durability is outside logging. The `.debug` rows have nowhere to go without Issue 06.
