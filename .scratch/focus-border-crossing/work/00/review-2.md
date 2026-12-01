VERDICT: APPROVED

Re-review, round 2. Reviewed `git diff 1324bcd5..HEAD` (commits 9a7cd014, 03b57866, 4de63135, 2658a5ff, fa752d0e, dbeedf40). The fixes touch only `.gitignore` and `.scratch/focus-border-crossing/` (probes `kit.swift`, `e1`, `e7`, `e8`, `work/00/discovery.md`, `work/00/review.md`). No koko source or test file changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major (owner-only session, but a defect visible in the code) | resolved | `e8-own-app-activates.swift:22-41,49-57`: an `NSStatusItem` titled "E8" with an "Open S" menu item whose target is `OpenS.open`, which runs `NSApp.activate()`, `makeKeyAndOrderFront`, `orderFrontRegardless` and logs `NSApp.isActive` before, right after and 1 s after. S is hidden in setup (`s.orderOut(nil)`). The step runner reads stdin on a background `Thread` (`kit.swift:415-418`) and runs `NSApp.run()` on main, so the menu click is handled while the probe waits for Enter. The step text tells the owner to click the menu before Enter. Compiles. |
| 2 | minor | resolved | `e7-ring-below-the-window.swift:26-33,48-61`: `showOutset(above:under:)` uses the same outset 6, stroke 6/12, radius 18 for above and below; control steps above T exist at full alpha and at 80% alpha for both variants. |
| 3 | minor | resolved | `kit.swift:212-219`: `labelled` checks `Labels.byID` or `Labels.byPID`; rows keep layer 0 or labelled at any layer, and the cutoff uses the same predicate. `chromeWindowID` labels Chrome's pid (`kit.swift:363`), so Chrome windows at other layers are logged. |
| 4 | minor | resolved | `e1-ring-above-a-foreign-window.swift:22-43`: snapshot of Chrome window ids on Enter, a 1 s poll up to 20 s for a new Chrome window at any layer, labelled with its layer, ring re-ordered 0.5 s after it appears; a log line when none appears. Step texts updated to "Within 20 s" (lines 71, 74). |
| 5 | minor | resolved | `.gitignore:34-35` ignores `.scratch/**/probes/logs/`; `git check-ignore -v probes/logs/x.log` (run by this review) reports `.gitignore:35`. |
| 6 | nit | resolved | `discovery.md:7` cites `FocusBorder.swift:32-46`. |

## Acceptance criteria

- [met] The probe scripts for E1 to E8 are in `../probes/`, each with a header comment that says what it creates and that it touches no other window. — The changed headers still carry a "Creates:" paragraph and "It touches no other window" (e1:5-8, e7:7-8, e8:9-11). The new code orders only the probe's ring and shows its own status item and window S; E1 reads Chrome's window list only and orders the ring relative to Chrome's id. All three changed probes compile with the kit (this review), and the relay records list exit 0 compiles of all eight at this HEAD.
- [not met] E1 to E5 and E8 were run on the owner's Mac, with koko quit for the session and opened again at the end. Their logs (CG order at each step) and the owner's notes are appended under `## Comments`. — Owner-only: needs the owner at the Mac with koko quit; no session has run yet (Issue Comments say so).
- [not met] E6 was run on the AW2724HF in arrangement A, or this Issue says plainly that it was not run. — Owner-only: needs the AW2724HF and the session; the Issue does not say yet.
- [not met] E7 was run, or this Issue says why not. — Owner-only: part of the session; not run yet.
- [not met] Each experiment's outcome names the decision it leads to, from the table above. — Owner-only: no outcomes until the session runs.
- [not met] The owner's usage is recorded: whether they use macOS Spaces, Stage Manager, the window screenshot picker, and zone padding 0. — Owner-only: needs the owner's answers.
- [not met] If any outcome changes the plan (option 3, option 5, a delayed order, a flag set, a Space rule, a gone-target guard, a rule for koko's own activation, or stopping), `../spec.md` and Issues 03 and 04 are amended before Issue 03 starts. — Owner-only: depends on the session's outcomes; spec.md and Issues 03/04 are unchanged.
- [not met] No real window was moved, resized, raised or closed by a script, and Herdr and T3 Code were not touched. — Owner-only: confirmed only after the session. The fixed code is consistent with it: no AX call, no event, no change to a foreign window.

## Checks run by this review

- `relay check-records`: 8 records at this HEAD, `swiftc` compiles of e1 to e8 with the kit, all exit 0. They compile a copy in `$TMPDIR`, so for the three changed probes this review compiled again from the worktree sources.
- Typecheck `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0.
- `swiftc -swift-version 5` of e1, e7 and e8 with `kit.swift`, each under `relay timeout 300`: exit 0.
- Test files: 0 cited from records, 0 run. The fixes add or change no test file and no koko source. The full suite is the ship driver's to run.
- No command was stopped by the runner at its bound.
- Not run: the probes on screen (koko runs here, and the helpers would open `.regular` windows on the owner's desk).

## Findings

None open or new.
