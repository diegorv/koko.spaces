# 18: The mouse tap's re-enable, hotkey recording, a refused combination and the zone a drop highlighted are written

**Status:** resolved
**Blocked by:** none

**What to build:**
- **The mouse tap.** `LiveMouseTap.handle` (`Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:85-87`) writes `mouse tap disabled by <timeout|user input>; re-enabled` at .error. It writes through the `EventLog` the tap already holds, with a `package` seam so that a test can call it.
- **Hotkey recording.** `Engine.beginHotkeyRecording` and `endHotkeyRecording` (`Engine+Settings.swift:261-268`) write `hotkeys off: recording` and `hotkeys on: recording ended` at notice. Neither line may start with `hotkey `, an oracle prefix.
- **The refused combination.** The refusal at `CarbonHotkeyRegistry.swift:59` names the modifiers as well as the key code.
- **The drop.** Every drop line of `DragLines.drop` adds `highlight <zone|none> zones <n>`, and the `dividers moved` outcome adds the zone layout before and after, as fractions.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 18, rows P1-90, P1-92, P1-101 and P2-90). Cut at triage on 2026-12-03 after the review of the remaining Issues ([review](../work/review-2026-12-03/review.md), Issue 18).
Decisions: D4, recommended and taken at triage: no new line starts with an oracle prefix. D6 and D8 dropped: the drop fields come from the states before and after, and the tap writes through its injected `EventLog`. The key combination is public: it is not a name.

## Problem and evidence

- **A disabled tap leaves no trace.** macOS turns an event tap off on a timeout or on user input, and koko silently turns it back on (`LiveMouseTap.swift:86-87`). That is the one cause of "zones never show when I drag" that leaves nothing in the file. It also rules "koko's tap was off" in or out for B8.

  It is not confirmed that macOS still sends `tapDisabledByTimeout` to a listen-only tap. Apple Developer Forums [thread 734237](https://developer.apple.com/forums/thread/734237) reports that a listen-only tap does not block delivery. The line costs about 3 lines either way.
- **Recording turns every hotkey off.** While a Settings row records a hotkey, all hotkeys are off. The recording stops when the window resigns key, disappears or changes page (`Sources/KokoSpaces/SettingsWindowView.swift:51-56`). A bug in one of those stop paths leaves the hotkeys dead with nothing in the file.
- **Two refused hotkeys can write the same line.** The switch family (⌃⌥⌘) and the send family (⌃⌥⌘⇧) use the same digit keys (`HotkeySettings.swift:25-26, :62-66`). So a refused "switch to 1" and a refused "send to 1" both write `Hotkey 18 not registered: status <s>`.
- **No line writes a zone layout.**
  - Issue 24 compares placements, not layouts. Issue 27's variants line compares counts, the active index and names.
  - The layout on `dividers moved` is the only route to what a split became: B9's 0.115, and `bug-audit-2026-12-02` Issue 07, where an accordion's inner-edge resize moved the divider 45 pt for a 15 pt drag.
  - The highlight and the zone count tell a drop that found no zone from one that found the wrong one (B8 and B9, in part).
  - `DragLines` already reads `arrangements[configuration]?.zoneLayout` (`DragLines.swift:90`), and `shownWorkspace(on:)` is `package` (`WorkspaceState.swift:197`).

Multiple displays:
- The tap and hotkey lines do not depend on the display count.
- The drop fields concern the display under the cursor and the window's own display. They have never been read on two displays, and neither have Issue 25's `crossed` and `snapped` outcomes.

## Acceptance criteria

- [x] **The tap:** each disable type writes one `mouse tap disabled by …; re-enabled` line at .error, through the seam.
- [x] **Recording:** a recording's start and end write `hotkeys off: recording` and `hotkeys on: recording ended` at notice. Neither starts with `hotkey `.
- [x] **The combination:** a refused ⌃⌥⌘1 and a refused ⌃⌥⌘⇧1 write different lines.
- [x] **The drop:**
  - every drop line carries `highlight <zone|none> zones <n>`;
  - a `dividers moved` drop carries the layout before and after.
- [x] **No oracle prefix:** the lines start with none of the oracle's prefixes.
- [x] **Tests, written first and seen failing:**
  - a `LiveMouseTap` seam test with a temp-folder `EventLogFile`;
  - an Engine recording test;
  - a refusal-text test with a refusing registry;
  - `DragLines` tests on built states;
  - `e2e/src/oracles/events.test.ts`: the drop fixtures updated, and the new lines parsed as `other`.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: `phmp-10` (a mouse-down that sees an empty window list, `PointerService.swift:172-183`) is P1-83 in the report and belongs to Issue 15, not here.
- 2026-12-02: The report does not say whether a key combination in `<combo>` is public or private. This Issue treats it as public, because a key combination is not a name, and triage may move it to the private part.
- 2026-12-02: `LiveMouseTap.handle` is private, so the disable path needs a test seam. Multi-display behavior of the drop lines is not hand-tested.
- 2026-12-02: Whether the drop lines are `drop <n> ...` or `note <n> <slug> ...` follows the line format Issue 10 settles for decision notes. The content of the table is the same either way.
- 2026-12-02: P1-99, P1-100 and P1-103 moved to Issue 25, on the Engine side, read from the drag state before and after. The blocks on 05 and 10 are soft for them, because the Engine already holds both states. Still here: the hotkey, mouse-tap and pointer-grab rows, P1-101's divider reasons and P1-102. Review notes: [validate-17-18-19](../work/mvp-ranking/validate-17-18-19.md).
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut to the tap re-enable, the recording lines, the refused combination's modifiers and the drop fields after the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. The blocks on 05 and 10 are gone. Cut, kept in the report (section 8, Issue 18): the HotkeyService `registered n refused k` summary (it repeats the per-binding .error lines), `hotkeys unregistered: stopped` (it repeats the trust lines), the pointer-grab rows (unreachable, or `.debug` with nowhere to go), P1-101's divider reasons beyond the layout, and P1-102. P1-102 (a press that armed and never moved) would fire on every text-selection drag in a tracked app; if B8 comes back, gate a line on a press near the window's edge. Corrections from the review: P1-92 was not fully done by Issue 22 (the refusal names no modifiers), and `bug-audit-2026-11-30` Issue 08 (Esc during a variant prompt) already shows through the `hotkey <kind>` press line plus Issue 27's view line.
- 2026-12-03: No `E2E:` line: only the text of the lines changes, not the desk, and the fixtures show they still parse.

- 2026-12-03, branch `issue/18-hotkeys-mouse-tap-pointer-and-drag-outcomes`: docs(scratch): discovery for the tap, recording, refusal and drop lines; feat: write each mouse tap disable and its re-enable; feat: write when hotkey recording turns the hotkeys off and on; feat: name the modifiers of a hotkey the system refuses; feat: write a drop's highlight, zone count and moved layout; test(e2e): copy the new drop, tap and hotkey lines and parse them as other; docs: describe the tap, recording, refusal and drop lines; style: wrap the drop line code and tests to the line length; docs(scratch): review of the tap, recording, refusal and drop lines. Deliver: no findings to fix. Tests: exit=0 at 3781f14f (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/18-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/18/review.md, by claude).
