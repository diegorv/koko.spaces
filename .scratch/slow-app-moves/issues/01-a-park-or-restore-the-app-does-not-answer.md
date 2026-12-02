# 01: A park or restore that the app does not answer in time

**What to build:** a park or restore that fails because the app did not answer in time (`AccessibilityError.cannotComplete`, AXError `-25204`) is tried again, 1 s after each failed attempt, until it lands or 30 s have passed since its first failure. Only then is it logged as not carried out and dropped, as every failed move is today. While it waits, its app's lane in `EffectDispatcher` is paused, so a focus queued behind a restore runs once, after the restore lands. A newer move of the same window replaces it. Other errors and focuses are not retried. This is option B of the triage (`../work/triage.md`), chosen by the owner on 2026-12-02. The owner also approved inverting the `tested` spec rule "A failed move is logged and not retried" for timeouts, and changing the existing tests named below.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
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

## Triage (2026-12-02)

The full record, with the runs and the four option evaluations, is `../work/triage.md`. In short:

- **What the owner saw:** Herdr on the left half of workspace 2, and Unity over GitHub Desktop on the right half.
- **It does not fix itself.** After a failed park, Unity stayed over workspace 2 for about 2 minutes (run2), until a mouse-up started a scan. After a failed restore, workspace 6 stays empty and the focus fails too (run3). Pressing ⌃⌥⌘6 again while workspace 6 is shown does nothing (`effects 0`, run4).
- **What Unity was doing at 16:53–16:54:** script compiles and domain reloads, inside synchronous asset refreshes of 13.7 s and 18.2 s. A real domain reload kept Unity from answering AX for 4.39 s and 5.39 s.
- **How it reproduces:** `../work/repros/repro.sh` keeps Unity's main thread busy through the Unity Pipeline CLI and switches as soon as Unity stops answering AX. Every failed park reproduced, and so did the failed restore.

## Acceptance criteria

- [ ] A park or restore that fails with `AccessibilityError.cannotComplete` goes back to the head of its app's lane and is carried out again 1 s later. Retries repeat until one lands or 30 s have passed since the first failure. Then it is dropped with today's `effect not carried out:` line, unchanged in format. Each failed attempt before that writes a debug line, not that line.
- [ ] Any other error from a park or restore is logged and dropped at once, as today. A focus is never retried on its own.
- [ ] While a retry waits, the app's lane is paused. A focus enqueued behind a restore runs once, after the restore lands or is dropped. Other apps' lanes are not affected.
- [ ] A newer park or restore of the same window, enqueued while a retry waits, replaces the waiting one, as `enqueue` already does for pending moves. In the 6 → 2 → 6 case, the window ends where the newer move puts it, and the replaced one is never carried out.
- [ ] While a retry waits, the window counts as being moved (`windowsBeingMoved`). Observations ignore its position, and a re-park of it is dropped as `movePending`, as for any pending move today.
- [ ] A retry stops when the app has quit (no running app for its pid). `stop()` cancels a scheduled retry, and `finished()` does not wait for one, so quitting koko is not delayed.
- [ ] Engine tests with `FakeWindowSystem.failingCalls` and `FakeScheduler`, each seen red before the change:
  - a park that fails once with `cannotComplete` is carried out again after 1 s, and the window ends at its park point;
  - a restore that fails once is carried out again, then its focus runs once;
  - a newer restore replaces a waiting park;
  - a move still failing after 30 s is dropped with the `effect not carried out:` line;
  - an error other than `cannotComplete` is not retried;
  - `stop()` cancels a waiting retry.
- [ ] The existing tests the owner approved changing are updated: `EngineDispatchTests.swift:705`, `:723` and `:744` (a window whose restore failed is reported at its park point) and `RandomEngineRun.swift:924` (`willCall` pairs each call with one event). The report of a window left at its park point is still tested, after the give-up or with an error that is not retried.
- [ ] `docs/spec/parking-and-rescue.md` matches the change:
  - "A failed move is logged and not retried" describes the retry for timeouts;
  - "What you see when a park fails" and "What you see when a restore fails" give the retry and its limits, and the fact from run4 that pressing the shown workspace's hotkey does not restore a window whose restore was dropped;
  - "Fixed values" gains the 1 s pause and the 30 s limit;
  - the "Not covered" line about retries and the open point about the re-park trigger are updated;
  - each changed behavior states its multi-display status: not checked on two displays.
- [ ] `docs/manual-checks.md` gains a check, "A move while the app does not answer", that runs `.scratch/slow-app-moves/work/repros/repro.sh` on one display, with `BUSY=reload` and `BUSY=sleep`:
  - park case: `START=6`, target 2;
  - restore case: `START=2`, target 6;
  - expected: the park or restore lands within about 2 s of Unity answering again;
  - the steps keep the check rules: never close Herdr or T3 Code, and back up first.

No catalogue scenario of `.scratch/archived/real-e2e/spec.md` hangs an app, so this Issue has no `E2E:` line. The desk check is the manual check above. After the merge the Issue stays `ready-for-human` until the owner runs it and records the result here.

## Comments

- 2026-12-02: written from the session that read the logs. Multi-display status: one display only (the AW2724HF). Nothing was seen or checked with two displays. No `E2E:` line yet: triage picks the scenarios.
- 2026-12-02, triage: reproduced, failed parks and the failed restore alike, by keeping Unity busy through its Pipeline CLI. Answers to the questions above, the four option evaluations and the decision: `../work/triage.md`. Still one display only.
- 2026-12-02: the owner chose option B. The 1 s pause and the 30 s limit come from the option B report (`../work/evidence/option-b.md`). Unverified, and left to the implementer: which AXError a pid that has quit returns, and whether AX stays blocked through a 13–18 s asset refresh. Ready for agent.
