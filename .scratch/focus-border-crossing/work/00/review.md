VERDICT: CHANGES_REQUESTED

Reviewed `git diff main...HEAD` (5 commits, 1bc13afa..eabe1116). The diff touches only `.scratch/focus-border-crossing/` (the Issue's Comments, `work/00/discovery.md`, `probes/kit.swift`, `probes/run.sh`, `probes/e1-*.swift` to `probes/e8-*.swift`). No koko source or test file changed.

## Acceptance criteria

- [met] The probe scripts for E1 to E8 are in `../probes/`, each with a header comment that says what it creates and that it touches no other window. — `probes/e1-ring-above-a-foreign-window.swift` to `probes/e8-own-app-activates.swift` exist; each header has a "Creates:" paragraph and the sentence "It touches no other window" (e1:5-8, e2:7-8, e3:6-8, e4:6-7, e5:6-7, e6:7-8, e7:6-7, e8:6-8). The kit (`kit.swift:1-5`) says the same for the shared code. A grep of `probes/*.swift` finds no AX call, no CGEvent, no AppleScript and no window-title read in the new files; the only `terminate` is of the probe's own helpers (`kit.swift:342`). All eight compile with the kit (run by this review, see Checks).
- [not met] E1 to E5 and E8 were run on the owner's Mac, with koko quit for the session and opened again at the end. Their logs (CG order at each step) and the owner's notes are appended under `## Comments`. — Owner-only: needs the owner at the Mac with koko quit. The Issue's Comments (line 79) say no probe has run on screen; koko is running here (pid 1549), and the probe refused to start (checked by this review).
- [not met] E6 was run on the AW2724HF in arrangement A, or this Issue says plainly that it was not run. — Owner-only: needs the AW2724HF and the session. The Issue does not yet say either.
- [not met] E7 was run, or this Issue says why not. — Owner-only: part of the session; not run and no reason recorded yet.
- [not met] Each experiment's outcome names the decision it leads to, from the table above. — Owner-only: there are no outcomes until the session runs.
- [not met] The owner's usage is recorded: whether they use macOS Spaces, Stage Manager, the window screenshot picker, and zone padding 0. — Owner-only: needs the owner's answers; not in the Issue yet.
- [not met] If any outcome changes the plan (option 3, option 5, a delayed order, a flag set, a Space rule, a gone-target guard, a rule for koko's own activation, or stopping), `../spec.md` and Issues 03 and 04 are amended before Issue 03 starts. — Depends on the session's outcomes, which do not exist yet; spec.md and Issues 03/04 are unchanged on this branch.
- [not met] No real window was moved, resized, raised or closed by a script, and Herdr and T3 Code were not touched. — Owner-only: can only be confirmed after the session. Code evidence is consistent with it: the probes order only their own panel relative to foreign ids and change only their own and their helpers' windows.

## Checks run by this review

- `relay check-records`: one record at this HEAD, a `swiftc` compile of e1 with the kit (exit 0). No test files are covered by records; cited from records: 0 test files.
- Typecheck `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0.
- Compiled all eight probes with `kit.swift` (`swiftc -swift-version 5`, the same command as `run.sh`) under `relay timeout 540`: exit 0, no errors or warnings.
- Ran the compiled e1 probe with koko running: it printed "koko is running. Quit koko first, ..." and exited 1, so the koko guard works with the installed bundle id (`dev.diegorv.koko-spaces`, `Bundle/Info.plist:16`).
- Test files run: 0. The diff adds or changes no test file and no koko source, so there is no test file of changed code; the test verdict rests on the typecheck and the probe compiles above. The full suite is the ship driver's to run.
- No command was stopped by the runner at its bound.
- Not run: the probes on screen. Starting a helper would open `.regular` windows on the owner's desk while koko runs, which the Issue forbids.

## Findings

1. **major** — `.scratch/focus-border-crossing/probes/e8-own-app-activates.swift:35-44`. E8 triggers the activation from an Enter typed in the terminal and uses cooperative `NSApp.activate()`. On macOS 14 and later that call is refused when the user is engaged with another app, and here the user has just typed into the terminal; the repo says so itself (`docs/swift.md` SW-17, and discovery's "Defaults taken", which is why T's raise uses `activate(ignoringOtherApps:)` instead). koko's real path is different: Settings opens from a menu-bar menu click, which gives koko the activation. So E8 will most likely log `probe active: false` and only measure `orderFrontRegardless` of S without activation, leaving the question (does the ring's own app becoming active bring the ring to the front of the level?) unanswered, and a second session with koko quit would be needed. Fix: open S the way koko does, from a menu of an `NSStatusItem` owned by the probe (or add a step where the owner clicks S, an activation the user grants), and log `NSApp.isActive` right after the calls as well as at 1 s.
2. **minor** — `.scratch/focus-border-crossing/probes/e7-ring-below-the-window.swift:19-29,38-49`. The Issue's E7 compares the colour next to the edge "with the same ring above T". The probe compares the below-T ring (6 pt fully outside, radius 18) only with koko's centred ring above T (3 pt over T's edge, radius 12). Different geometry confounds the comparison that decides E7 ("colour unchanged" vs "a dull ring", e.g. from T's shadow). Fix: add the control steps: the same fully-outside and under-the-corners rings (same outset, stroke and radius) ordered above T, at full alpha and at 80% alpha.
3. **minor** — `.scratch/focus-border-crossing/probes/kit.swift:216`. `Ring.log` keeps only layer-0 windows and windows labelled by id, so a window of T, C or Chrome at another layer is never logged. If a Chrome bubble or the omnibox popup sits at a non-zero layer, the E1 log cannot show where the ring is relative to it, though the Issue asks for the CG order with layers. Fix: also keep windows whose owner pid is labelled (`Labels.byPID`), at any layer.
4. **minor** — `.scratch/focus-border-crossing/probes/e1-ring-above-a-foreign-window.swift:20-25,53-57`. The Chrome steps fire once, 6 s after Enter, with no repeat. Opening a permission bubble by hand (switch to Chrome, trigger a site's prompt) can take longer; then the log shows no bubble and the only way to retry is to run E1 again from the start. Fix: wait for Chrome to become active and then poll the on-screen list for a new Chrome window (or log every second for a window of, say, 15 s), ordering the ring once one appears.
5. **minor** — `.scratch/focus-border-crossing/probes/kit.swift:33`. Logs are written to `probes/logs/` inside the repo, and that folder is not ignored (`git check-ignore` finds no rule; `.gitignore:32` ignores only `.scratch/**/ledger.md`). After the session the main checkout carries untracked log files that list the owner names of every on-screen app, which an `git add -A` would commit. Fix: add `.scratch/focus-border-crossing/probes/logs/` to `.gitignore`, or write the logs under `$TMPDIR` and print the path.
6. **nit** — `.scratch/focus-border-crossing/work/00/discovery.md:7`. Cites `FocusBorder.swift:40-55` for the panel setup; on this tree it is lines 32-46. Fix the reference.

## Resolution

Round 1 fixes. All six findings were correct; none rejected. Each probe was compiled with `kit.swift` (`swiftc -swift-version 5`), not run on screen.

1. Fixed, `fa752d0e`. E8 now puts an "E8" item in the menu bar; its "Open S" item runs the activation (`NSApp.activate()`, `makeKeyAndOrderFront`, `orderFrontRegardless`) from a menu click, as koko's Settings does. S starts hidden. It logs `NSApp.isActive` before the calls, right after them and 1 s later.
2. Fixed, `2658a5ff`. E7 adds control steps with the same fully-outside and under-the-corners rings (same outset, stroke and radius) ordered above T, at full alpha and at 80% alpha. `showBelow` became `showOutset(above:under:)`.
3. Fixed, `03b57866`. `Ring.log` keeps every window whose owner pid is labelled (`Labels.byPID`), at any layer, and the lowest-labelled cutoff counts pid labels too.
4. Fixed, `4de63135`. The E1 Chrome steps snapshot the Chrome window ids when the step starts, poll once a second for up to 20 s for a new Chrome window at any layer, label it, and order the ring above Chrome 0.5 s after it appears. After 20 s without one they log it and do not order.
5. Fixed, `9a7cd014`. `.gitignore` now ignores `.scratch/**/probes/logs/` (checked with `git check-ignore -v`).
6. Fixed, `9a7cd014`. `discovery.md:7` now cites `FocusBorder.swift:32-46`.
