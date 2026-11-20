# 06: How real apps open in the background

**What to build:** nothing in koko, unless the owner decides that the timing log comes from a probe in koko (see Notes). The human launches 3-5 real apps in the background and records a timing log for each, so that the owner can choose who places a launched window in MVP 02:
- B: the platform places it directly;
- C: the core decides and every move is an Effect.

Results go under Comments. This Issue is the human's: an agent launched on it changes nothing, reports that it is `ready-for-human` and ends blocked.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Why: reading the code cannot settle how real apps behave when opened without being activated (a Chrome session of several windows, a splash window, an Electron app that resizes), or whether one re-check after a settle delay is enough. This Issue measures that. A second open item, whether the difference in latency between B and C can be seen, needs koko's own step to be timed. This Issue does not time it (see "Not measured here"), so that item stays open unless the owner adds a probe.
- Before the first launch, the owner decides where the timing log comes from: commands run outside the repository, with no change to koko, or a Debug-submenu probe added to koko first, as an agent Issue of its own with its own tests. No method was checked when this Issue was written. The Debug submenu shows no frames today (Sources/KokoCore/Debug/DebugWindowList.swift:4-25).
- Pick apps that differ: Chrome with a session of several windows, one Electron app, one app with a splash window, one native app, and Zoom if it is in use.
- Launch each app while it is closed, without bringing it to the front, standing in for MVP 02's `activates = false` (.scratch/archive/mvp-02-apps-come-back/spec.md:36). `open -g -a <App>` was not checked as a stand-in.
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

- [x] 1. For each app: time to the first window, time to a stable frame, number of windows, splash or not, and front or not, written under Comments.
- [x] 2. For each app: whether one re-check after a 0.35 s settle delay would have found its final frame.
- [x] 3. The results are handed to the owner. The choice between B and C is made after this Issue, outside this batch; if it is made in the same sitting, it is noted under Comments.

## Comments

- 2026-11-19, measured by an agent on the owner's Mac (main display 1920x1080 only, koko 025a7ea running, Workspace 1 active). Timing log source: commands outside the repository, no change to koko: a Swift probe (CGWindowListCopyWindowInfo, NSWorkspace) started the launch at t=0 and polled every 50 ms (ticks came about 65 ms apart) for 20-25 s, logging each layer-0 window of the new process with its top-left frame, on-screen flag and alpha, the frontmost app, and when koko's state.json first listed the window as a workspace member. Launch command: `open -g -a <App>` with the app closed (Chrome: `open -g -n -a "Google Chrome" --args --user-data-dir=<test profile>`, a separate test profile, since the owner's Chrome was open and its profile does not restore the session). Times are seconds from the launch; "on screen" is the first tick the window was on screen.

  | App | First window on screen | Last frame change | Windows | Splash | Came to front | koko joined |
  |---|---|---|---|---|---|---|
  | Notes (native) | 0.68 | none after 0.68 | 1 (plus one 500x500 window never on screen) | no | no | 1.66 |
  | Obsidian (Electron, two vaults) | 0.85 and 0.94 | none: both frames were set (448,84 1024x800) at 0.65, before they came on screen | 2 | no | **yes**, at 0.85 | 1.01 |
  | Affinity (splash) | 3.63 (main window, 0,31 1920x930) | none after 3.63 | 1 | a 587x511 window was created at 1.42 and framed at 1.62, but was never reported on screen and was not destroyed | no | 3.83 |
  | Chrome, session of 4 windows (`--restore-last-session`) | 0.45 on screen with alpha 0, alpha 1 at 0.55-0.62 | none: every window came on screen at its final frame | 4 | no | no | 0.62, all four in one state write |
  | Chrome, no session (one new window) | 0.48 on screen with alpha 0, alpha 1 at 0.54 | none | 1 | no | **yes**, at 0.34 | 0.54 |

  Chrome also created 6-7 helper windows that were never on screen (1920x30, 1x1, 500x500); Notes and Affinity each had one 500x500 window off screen at 0,580.
- 0.35 s settle re-check (criterion 2): for every app above, a re-check 0.35 s after the window first came on screen would have found its final frame. No window changed its frame after coming on screen within 20 s; the only moves happened before that (Obsidian's frame was set while still off screen). Not seen: an Electron app that resizes after showing, or a splash that is replaced on screen.
- `open -g` as the stand-in for `activates = false`: it is not one. Obsidian and a Chrome launch that opened a fresh window both came to the front despite `-g`; Notes, Affinity and the Chrome session restore did not.
- Not measured: Zoom (not installed); koko's own step before a move (no probe in koko, as decided); external displays; launches into a workspace other than the active one. The koko-joined time includes koko's state write, so it is an upper bound on when koko decided.
- Raw logs and the probe: `.scratch/mvp-01-hardening/work/06/`.
- 2026-11-19, E17 decided by the owner in the same sitting: **C**, the core decides and every move of a launched window is an Effect. Two independent evaluations (Opus, no shared context; one judged the long term, one the user and the delivery of MVP 02) both chose C, at about 80 % and 75 % confidence: the claim lives in the core under every option, so B saves no core work and adds a second mover, an ADR-0002 amendment and an exemption in the random run's write-before-call check. Reports, unedited: `.scratch/mvp-01-hardening/work/06/evaluation-long-term.md` and `evaluation-user-delivery.md`. Left for the triage of mvp-02-apps-come-back Issue 04: whether a claim is persisted (plan Q2; both reports suggest transient), a timing log around `handle` and `persist` as an acceptance line, how the activation rule treats a launched app that activates itself (Obsidian and a fresh Chrome window did, despite `open -g`), and plan Q4.
