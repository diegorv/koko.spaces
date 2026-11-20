# E17 evaluation: the long term

Independent evaluation (Opus, no shared context, read-only), 2026-11-19. Unedited.

## 1. The decision

In MVP 02 koko launches an app for a missing member, and the app's new window has to land in that member's zone. Someone has to issue that move. Under **B**, a platform-side placer waits for the window and moves it itself, outside `handle(_:)`. Under **C**, the reducer sees the window in an observation, binds it to the claim and returns an ordinary `.restore` effect, which the dispatcher carries out after the state write. The decision has to be judged over MVP 02 to 04: templates, several displays and shared windows.

## 2. The options

One fact holds under every option: **the claim lives in the core**. Issue 04 makes the planner pure and gives each member its own claim (`.scratch/archive/mvp-02-apps-come-back/issues/04-…md:5,8`). Its own acceptance test is already C-shaped: "a new window of a claimed app fills the claimed member and is restored to its placement" (`:16`). So B does not save any core work. It adds a second owner to the claim's lifecycle.

| | B: the platform places | C: the core decides, effect | H: the core picks the frame at launch, the platform places |
|---|---|---|---|
| Build cost | Platform placer, its own way of picking the window, ADR-0002 amendment, exemption in the random run | Claim states and 1-2 timer events in the core; the existing `.restore` does the move (`Effect.swift:9`) | Like B, plus the frame carried on the launch effect |
| Guarantee from the random run (`RandomEngineRun.swift:572-603`: each call follows its event's write, none while untrusted, `:575`) | Weakened for the newest code path | Kept unchanged | Weakened |
| Coalescing per window, latest wins (`EffectDispatcher.swift:158-160`, SW-12) | Bypassed: a switch's park and the placer's move race | Kept by construction | Bypassed |
| Positions of windows still moving are ignored (`EffectDispatcher.swift:131-135` → `Engine.swift:196-199` → `WorkspaceState+Observed.swift:277`) | The placer's moves are invisible to it unless rebuilt | Kept | Invisible |
| Stops on trust revocation (`EffectDispatcher.swift:74-81`) | Must be rebuilt | Kept | Must be rebuilt |

**What B protects:** latency, in principle. It can move the window without waiting for a full scan.

**What B costs over time:**
- Every other way a window gets into a zone is reducer plus effect:
  - the title match (Issue 02 `:3,9`)
  - the non-active workspace case, which parks the window (Issue 02 `:11`)
  - the single place event that templates and the CLI reuse (Issue 05 `:3`; templates spec `:28-29`)

  Under B, launched windows are the only exception. The same template apply would place open windows through the core and launched windows through the platform.
- MVP 03 adds a zone layout per display and display changes that settle in steps (`archive/mvp-03-several-displays/spec.md:13,18,31`). MVP 04 adds a separate placement per workspace for shared windows (`archive/mvp-04-edit-and-share/spec.md:24,30`). Under B each of these needs a platform-side twin, or the placer reads core state that has gone stale by the time the window appears (Affinity took 3.63 s).

**The failure modes B makes likely are the ones MVP 01 hardening just fixed.** Issues 01, 02, 03, 07 and 08 were all about how the core sees a window while it is being moved, or about where a park actually lands. B also has to pick the window. That choice is hard, and Eligibility (`Eligibility.swift:30-62`) already makes it correctly. Chrome created 6-7 helper windows that never came on screen. Affinity kept a 587x511 window that never came on screen. koko joined only the real windows (Issue 06 Comments `:40-48`; `work/06/logs/`).

**What C costs:**
- New Event cases (SW-40).
- More branches in the observed rule. It is already 335 lines and was split once to bring its complexity down (hardening Issue 04).
- Claim state in the core. Keeping it transient has precedent: five fields are excluded from the file today (`WorkspaceState.swift:17-33,62-64`). A transient claim needs no SW-35 migration.
- The Engine's settle and give-up timers. B needs these too (spec `:37`).

**C's latency, as far as the code shows:** the move rides the same `observed` step that already joins a new window (`Engine.swift:200-219`, `WorkspaceState+Membership.swift:6-21`). I infer this adds no extra loop step for the first placement; only the re-check adds one. Measured upper bounds for scan plus step plus write ("koko joined" in Issue 06):

| App | Visible | koko joined |
|---|---|---|
| Chrome, new window | 0.54 | 0.54 |
| Chrome, session of 4 windows | 0.55-0.62 | 0.62 |
| Obsidian | 0.85 | 1.01 |
| Affinity | 3.63 | 3.83 |
| Notes | 0.68 | 1.66 |

Notes' 1 s gap is likely a detection delay (inferred: it was probably caught by the 2 s window-id check, `Engine+Observing.swift:6,76-89`). Detection is the same under B and C.

**C's real risk (inferred, not measured):** placement waits for a full scan. Each app gets a deadline of up to 3 s (`WindowScan.swift:14`), so one slow app could delay a launched window's move by seconds. B's placer, working per app, would not wait.

**H** looks like a compromise but carries B's costs. The frame is chosen up to 3.6 s before the window exists, and a switch in between makes it stale.

**Measure first.** A probe in koko is its own agent Issue with tests (Issue 06 `:16`). For this decision its value is low:
- Under C the first move needs no extra loop step, so timing the loop step cannot separate B from C.
- The numbers that could matter are different ones: how long a scan takes while an app is busy or hung, and how big the visible jump is.

## 3. Missing information

- **How long a scan takes while an app is hung or launching.** This is the only number that could favour B. It can be measured after C is built, through release gate item 6 ("its window's jump into the zone is small") and a log line. Getting it first is not worth an extra Issue.
- **Whether the 0.35 s settle delay before placing is needed.** No measured window changed its frame after coming on screen. Placing at first sight with one re-check would remove more latency than B could save.
- **Not seen:** an Electron app that resizes after it shows, a launch into a non-active workspace, external displays.

## 4. Verdict

**C**, with about 80 % confidence for the long-term frame. It keeps:
- one mover
- the write-before-move guarantee, with its test unchanged
- one placement path that templates, the CLI, MVP 03 and MVP 04 extend in one place

It also avoids the whole class of bugs the hardening batch just paid for. Its costs are mostly ones the core carries anyway, since the claim has to live there in every option.

**What would change it:** a measurement showing that the full scan routinely delays a launched window's move by hundreds of milliseconds and visibly. Even then, the first fix to try is inside C: a scan triggered by the claimed app's own notification, or an observation of one app. B would become right only if that fix turns out to be more invasive than a second mover. I have not checked this.

Not checked: I read code and logs only. I ran no build or tests, and the latency points marked "inferred" are not measured.
