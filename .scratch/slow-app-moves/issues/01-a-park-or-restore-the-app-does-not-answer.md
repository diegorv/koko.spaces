# 01: A park or restore that the app does not answer in time

**What to build:** not decided yet. First find out what the owner saw when Unity did not answer four parks and restores in a row, and whether it went beyond what `docs/spec/parking-and-rescue.md` already describes for a failed park or restore. Triage then picks the fix, or closes this as working as specified.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: the owner's report on 2026-12-02, "parece que achei um bug no nosso app ao usar ele com o unity rodando" ("looks like I found a bug in our app when using it with Unity running"), and the logs read in that session.

## Problem and evidence

The setup was the owner's Mac with koko 0.3.5-de420a0 (pid 5291) and one display, the AW2724HF. The Unity 6.6 editor window ("Game - Emberwake … Unity 6.6 (6000.6.11f1) <Metal>", key 306, bundle `com.unity3d.UnityEditor5.x`) was the only window of workspace 6 (id 9).

The unified log has four failures, all from KokoSpaces pid 5291, at local time −03:00:

| Local time | Line |
| --- | --- |
| 16:53:57.965 | `effect not carried out: park of window 306 (com.unity3d.UnityEditor5.x): AccessibilityError 1` |
| 16:54:18.925 | the same, park |
| 16:54:32.788 | the same, restore |
| 16:54:34.796 | the same, park |

- At that build, `AccessibilityError 1` was `.cannotComplete`: Unity did not answer within the 1 s messaging timeout (`AccessibilityWorker.messagingTimeout`). This was checked with `swiftc` on the same enum. `AccessibilityErrorTests` also failed with that code before b78e571e. Since b78e571e the line gives the AXError code, `-25204` for this case.
- The day file has a koko event 1.5 to 4 s before each failure that parks or restores Unity. In UTC: 19:53:54 `switchToNumber 1` [9 → 1], 19:54:17 `activated` [9 → 2], 19:54:31 `switchToNumber 6` [→ 9] and 19:54:32 `switchToNumber 2` [9 → 2]. The match rests on timing only, since no id links an effect to its event.
- Not every move timed out. The switches into workspace 6 and back out at 19:54:09 and 19:54:10 UTC logged no failure.
- Later, from 16:58:52 to 17:00:56, the session ran a live capture: `log stream` at debug level and a sampler of every window's frame every 0.25 s. About fifteen switches into and out of workspace 6 logged no failure. Each time, 0.1 to 0.25 s after the switch, Unity sat in its zone (0,75, 1920 × 939) or at its park point (1919,986). The owner could not reproduce it.

Captures, local and git-ignored, in `tmp/unity-park-timeout-2026-12-02/`:
- `effect-failures.log`: the four lines above.
- `events-tail.log`: `koko log --last 400`, which covers 16:53–16:55.
- `stream.log` and `frames.log`: the capture that did not reproduce it.
- `state.json`: `koko state` at about 16:55.

## What the spec already says

- `docs/spec/parking-and-rescue.md`, What you see when a park fails (`untested`): the window stays visible while koko holds it as parked. The next observation that sees it re-parks it as escaped, capped at 3 a minute. Nothing triggers that observation on purpose. While the app does not answer, its windows are not looked at, so they stay visible.
- The same file, What you see when a restore fails (`untested`): the window stays at its park point while koko holds it as shown. Switching away and back brings it.
- The same file's open points: what triggers the scan that re-parks a window after a failed park is not settled.
- Related: `.scratch/bug-audit-2026-12-02/issues/01-coalesce-window-scans.md`. While one app hangs, every new trigger cancels the scan in flight, which delays any re-park further.

So with Unity busy, the documented result is a Unity window over another workspace until a later scan re-parks it, or a workspace 6 without Unity until the next switch. Whether that matches what the owner saw, and for how long it lasted, is not known.

## To find out at triage

1. What the owner saw: Unity over workspace 2 or 1, Unity missing in workspace 6, or something else, and for how long.
2. Whether it fixed itself or needed another switch.
3. What Unity was doing at 16:53–16:54: compiling scripts, a domain reload, an asset import, play mode or a modal dialog.
4. Reproduction: start a script compile or a domain reload in Unity, switch away with ⌃⌥⌘2 while it runs, and record `log stream` and window frames. Check whether window 306 stays at (0,75) while workspace 2 is shown, how long it stays, and what moves it in the end.
5. The fix, if one is needed: a longer timeout for moves than for reads, a retry once the app answers again, or a re-park scan scheduled after a failed park. Each needs its own decision.

## Comments

- 2026-12-02: written from the session that read the logs. Multi-display status: one display only (the AW2724HF). Nothing was seen or checked with two displays. No `E2E:` line yet: triage picks the scenarios.
- 2026-12-02, triage: reproduced, failed parks and the failed restore alike, by keeping Unity busy through its Pipeline CLI. Answers to the questions above, the four option evaluations and the decision: `../work/triage.md`. Still one display only.
