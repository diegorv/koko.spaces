# E17 evaluation: the user and the delivery of MVP 02

Independent evaluation (Opus, no shared context, read-only), 2026-11-19. Unedited.

## 1. The decision

MVP 02 launches a missing app with `activates = false`. It waits for the app's window, applies a settle delay (0.35 s to start), places the window in its claimed member's zone, re-checks once, and gives up after about 20 s (spec.md:37). The open question is who issues the move. Under **B** the platform sets the frame itself. Under **C** the reducer decides and returns a `restore` Effect, which the Engine dispatches only after the runtime state is written (ADR-0005). The rest is needed under both options and is core work either way: the launch planner, the `launch(BundleID)` effect, the claim, the HUD, and the member taking the window (spec.md:36-37; Issue 04 criteria at lines 15-16).

## 2. The options

**What the user sees.** Measured on your Mac, no app changed its window's frame after the window came on screen. A re-check 0.35 s later would have found the final frame every time (Issue 06 Comments). The window therefore appears at the app's own frame and then makes one jump. The jump is the same distance under B and C. Only its timing differs.

**koko's step before a move.** Between an event and its effect, the code runs these steps in order:
1. A trigger asks for a scan (LiveObservationTriggers.swift:93-106).
2. `observeNow` reads the CG window list and every regular app over AX (LiveWindowSystem.swift:21-58).
3. `handle(_:)` runs in memory.
4. `persist` JSON-encodes the whole state off the main actor, writes it atomically and waits for the write (Engine+RuntimeState.swift:34-73).
5. The effect is dispatched (Engine.swift:192-221).

A new window that joins a workspace is already a state change, so steps 1-4 run today on every launch. The probe's "koko joined" time marks the end of step 4:

| App | Window on screen | In state.json | Gap |
|---|---|---|---|
| Chrome, 4 windows | 0.447 (alpha 0) / 0.549 | 0.616 | ≤0.17 s |
| Obsidian | 0.849 / 0.938 | 1.01 | 0.07-0.16 s |
| Affinity | 3.634 | 3.833 | 0.20 s |
| Notes | 0.675 | 1.662 | 0.99 s (unexplained, inferred to be detection) |

The gap includes the scan and the probe's ~65 ms polling. The handle and write share of it is therefore below about 0.07-0.2 s. My guess is a few ms for a small state (inferred, not measured). That is small next to the 0.35 s settle delay both options apply. The Notes outlier comes from how koko notices the window, which B and C share.

| | **B: platform places** | **C: core decides, Effect** |
|---|---|---|
| Latency vs C | Saves the step above, perhaps the scan too: likely tens of ms (inferred) | Settle delay plus one step |
| Wrong place or workspace | Two movers. The dispatcher's protections do not see B's move: `windowsBeingMoved` (Engine.swift:197), landings (EffectDispatcher.swift:175) and latest-wins coalescing (EffectDispatcher.swift:158-161). If the user switches during a launch, the platform restores a window the core has parked. The next observation reads it as escaped and re-parks it, which flickers and uses up the 3-per-minute cap (WorkspaceState+Observed.swift:264-273; EffectDispatcher.swift:21-22). | One mover. Parking a claimed window of a non-active workspace is already planned as a reducer test (Issue 02, line 11). The random run covers races with switches unchanged. |
| Focus stealing | Same for both: neither emits a focus effect | Same |
| Issues (inferred) | The core part (planner, claims, HUD), the Engine launcher, the platform placer, and 0-1 to fix the race: **3-4** | Core planner and claims, then the Engine launcher with timers: **2** |
| Approvals | Amend ADR-0002 ("No other code moves a window", 0002:11). Change the random run's rule that each call follows a written event (RandomEngineRun.swift:572-603). | None. New Event cases are compiler-guided (SW-40). A claim can be transient like `eligibility`, `drag` and `focusHistory` (WorkspaceState.swift:18-33), so no SW-35 migration is needed. |
| Existing support | Little. The platform would need zone geometry and claim state it does not own. | `restore` (Effect.swift:9), per-app lanes and coalescing, the write-before-effect test seam (`didHandle`), `Scheduler` and `FakeScheduler`. Eligibility already decides by observation time without a clock (Eligibility.swift:30-43). |
| Rework risk | High: the race fix, plus whatever MVP 03-04 adds to moves | Low. If the step proves slow, B can be added later as a narrow exception. |

The prior estimate in Issue 06 gives B 1-2 Issues. It leaves out that B still needs all of the core claim work.

**Hybrid ("C, the platform owns the clock").** The Engine schedules the settle scan and the re-check scan with the existing scheduler, and the core decides from `observation.time`. This is C with fewer new Event cases. I recommend it as the shape of C.

**Measure first.** Issue 06 Notes call for a Debug probe as an Issue of its own with tests. It would tell us little that changes the choice: the measured gaps already bound the step, and the settle delay outweighs it.

## 3. What is still missing

- **The handle + write time on its own.** Cheap to get: add timing logs around `handle` and `persist` as one acceptance line in C's Engine Issue. A separate Issue is not worth it.
- **Whether `activates = false` keeps focus.** `open -g` is not a stand-in for it: Obsidian and a fresh Chrome window came to the front anyway (Issue 06 Comments). If a launched app activates itself while its member is parked, the activation rule switches the desk to that workspace (WorkspaceState+Activated.swift:10, 33-37). Under C that is a reducer rule with a test. Under B it is not solved at all. This risk is worth checking early, under either option.
- **Untested cases:** an Electron app that resizes after showing, a splash window that gets replaced, Zoom, external displays, and launches into a workspace that is not the active one.

## 4. Verdict

**C**, using the hybrid shape above, with step timing as an acceptance line rather than a measure-first Issue. For what you would see, B's gain is likely tens of ms on top of a 0.35 s delay both share (inferred). C costs fewer Issues, needs no ADR or test-rule approval, and avoids a second mover whose switch races would show up as flicker or windows in the wrong workspace.

**Confidence: about 75%.** What would change it:
- handle + write measured above ~100 ms on a realistic state;
- an app that moves its window right after showing, so that reaction speed matters more than the 0.35 s settle delay;
- you asking for zero jump (a move before the window shows). Obsidian set its own frame while still off screen, so neither option could do that reliably.

Not checked: I did not run the app or the tests. The ~ms cost of the write and every Issue count are inferences from reading the code.
