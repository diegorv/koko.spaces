# 25: The Engine writes what each drag did: move or resize, and where the drop ended

**Status:** ready-for-agent
**Blocked by:** none

**What to build:**
- **Lines.** For pointer events, the Engine writes the lines in the table below, read from `state.drag`, the window's placement and its workspace before and after the event.
- **Where.** The call sits in `Engine.process` with Issue 24's diff.
- **No core change.**

Source: logging audit Issue 18, rows P1-99, P1-100 and P1-103, the Engine side. The owner asked for them on 2026-12-02 so the day file covers windows in zones.
Decisions: D4, recommended and open at triage: new lines with no oracle prefix. D1, decided by the owner: bundle ids go in the private part (Issue 22).

## Problem and evidence

- **No drag reaches the file.** Five days of day files hold no drag at all ([validate-17-18-19](../work/mvp-ranking/validate-17-18-19.md)). `pointer` events are `.debug` unless `shown` changed (`Sources/KokoPlatform/Engine/EventLogLine.swift:55-59`), and no line names the drop's outcome.
- **The outcome is decided silently.** `drop` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:81-133`) ends in one of these, and none is logged:
  - a snap to the highlighted zone;
  - a cross to another display;
  - a divider move;
  - a free placement;
  - nothing;
  - a return from its guard: show all, a window not shown, no owner, or a hidden workspace (`:86-91`).
- **Two replayed bugs needed it** ([bug-replay](../work/mvp-ranking/bug-replay.md)): zones-01's refused divider drags and the late-resize landing (B8, B9). Both were e2e runs, where the oracle stream has the debug `pointer` lines; on the desk nothing is kept.

Lines (category `events`, notice):

| Row | Line | Read from |
|---|---|---|
| P1-103 | `<n> drag window <k> armed -> moving` or `armed -> resizing` | `drag` before and after a `pointer .dragged` event; only the change of case, once per drag |
| P1-99 | `<n> drop window <k> <move/resize> shift <y/n> -> <outcome>` | `drag` before a `pointer .up` event, and the window after it |
| P1-100 | `<n> drop window <k> free placement not recorded: ws <id> has no arrangement for <configuration>`, at `.error` | a free drop after which the workspace has no arrangement for the current configuration; the optional chain at `WorkspaceState+Pointer.swift:126` then writes nothing |

The `<outcome>` of a drop:
- **`snapped zone <z> display <d>`:** the window's placement after is that zone.
- **`crossed display <d> ws <id>`:** the window's display or workspace changed.
- **`dividers moved`:** a resize that changed the zone layout of the window's workspace.
- **`free`:** the placement after is `.free` on the same display.
- **`nothing`:** none of the above changed.
- **`stayed: <show all/not shown/no owner/hidden workspace>`:** the guard's condition, read from the state before.

## Acceptance criteria

- [ ] **One line each:** a move or resize drag writes one `drag … armed -> …` line and one `drop` line. A click with no drag writes neither.
- [ ] **Every outcome:** each `<outcome>` above is written for the drop that made it, with the window key from the drag's grab.
- [ ] **The `.error` line:** a free drop into a workspace with no arrangement for the configuration writes the P1-100 line at `.error`.
- [ ] **Cheap on drags:** `pointer .dragged` events compare only the case of `drag`, so a drag does not run Issue 24's full diff on every mouse move.
- [ ] **No oracle prefix:** no line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`.
- [ ] **Tests, written first and seen failing:**
  - pure tests on constructed states, one per outcome;
  - an Engine wiring test through a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`) that drives `down`, `dragged` and `up`;
  - `e2e/src/oracles/events.test.ts`: a fixture for each new line shape, parsed as `other`.

E2E: zones-01, zones-02

## Comments

- 2026-12-02: Filed at 4d54cba0, after the MVP cut ([ranking](../work/mvp-ranking/ranking.md); the 18 slice was its first runner-up). `Sources/` has not changed since the audit's 1af3eea8. Not built and not reproduced live. The reviewer estimated 100-150 production lines for 18's slice, hotkey lines included; this Issue has no hotkey lines.
- 2026-12-02: Left out, and still in Issue 18:
  - the hotkey, mouse-tap and pointer-grab rows;
  - P1-101's divider reasons (magnet, clamp, skipped), which need a core reason;
  - P1-102, a mouse-down that arms nothing, which the reviewer found writes noise on ordinary clicks unless gated.
- 2026-12-02: Land after Issue 24: both add lines in `Engine.process` after the handle.
- 2026-12-02: Multiple displays: `crossed display` and the snap's `display <d>` concern several displays. Neither was read on two. zones-01 and zones-02 run on the laptop alone.
