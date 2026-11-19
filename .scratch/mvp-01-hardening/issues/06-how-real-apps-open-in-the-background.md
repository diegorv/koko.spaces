# 06: How real apps open in the background

**What to build:** nothing in koko, unless the owner decides that the timing log comes from a probe in koko (see Notes). The human launches 3-5 real apps in the background and records a timing log for each, so that the owner can choose who places a launched window in MVP 02:
- B: the platform places it directly;
- C: the core decides and every move is an Effect.

Results go under Comments. This Issue is the human's: an agent launched on it changes nothing, reports that it is `ready-for-human` and ends blocked.

**Blocked by:** none

**Status:** ready-for-human

**Notes:**

- Why: reading the code cannot settle how real apps behave when opened without being activated (a Chrome session of several windows, a splash window, an Electron app that resizes), or whether one re-check after a settle delay is enough. This Issue measures that. A second open item, whether the difference in latency between B and C can be seen, needs koko's own step to be timed. This Issue does not time it (see "Not measured here"), so that item stays open unless the owner adds a probe.
- Before the first launch, the owner decides where the timing log comes from: commands run outside the repository, with no change to koko, or a Debug-submenu probe added to koko first, as an agent Issue of its own with its own tests. No method was checked when this Issue was written. The Debug submenu shows no frames today (Sources/KokoCore/Debug/DebugWindowList.swift:4-25).
- Pick apps that differ: Chrome with a session of several windows, one Electron app, one app with a splash window, one native app, and Zoom if it is in use.
- Launch each app while it is closed, without bringing it to the front, standing in for MVP 02's `activates = false` (.scratch/mvp-02-apps-come-back/spec.md:36). `open -g -a <App>` was not checked as a stand-in.
- For 20 s from the launch, the timing log records the time and each window of the app with its frame. Mark:
  - when the first window appears;
  - when its frame last changes;
  - how many windows appear;
  - whether the app came to the front.
- With koko running, note when the window joins a workspace. Eligibility re-decides an unmanaged window for 5 s after it is first seen (Sources/KokoCore/Eligibility/Eligibility.swift:4-10, 36).
- Not measured here: koko's own step before a move (one loop step and the state write, Sources/KokoPlatform/Engine/Engine.swift:181-189). No log records it today.
- What each choice brings, from a read-only trade-off analysis (its Issue counts are guesses, and its latency points are inferred, not measured):
  - B: about 1-2 Issues, plus 0-1 to fix a race with a switch, plus the change to the random run. Lower latency. A second mover outside the reducer, logic duplicated in the platform, and a claim whose life is split between core and platform. Two things need approval: amending ADR-0002 ("No other code moves a window", docs/adr/0002-workspace-state-pure-reducer.md:11), and changing the random run's check that every window-system call follows a written event (Tests/KokoPlatformTests/Support/RandomEngineRun.swift:572-603).
  - C: about 2-3 Issues (the launcher seam and its timers, the claim's cycle in the core). One loop step and the state write before each move, plus the timer events. More state and more Event cases (SW-40), and a decision on whether a launch claim is persisted in the runtime state (SW-35) or kept only while koko runs.

**Rules:** SW-24; ADR-0002.

- [ ] 1. For each app: time to the first window, time to a stable frame, number of windows, splash or not, and front or not, written under Comments.
- [ ] 2. For each app: whether one re-check after a 0.35 s settle delay would have found its final frame.
- [ ] 3. The results are handed to the owner. The choice between B and C is made after this Issue, outside this batch; if it is made in the same sitting, it is noted under Comments.

## Comments
