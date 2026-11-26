# 37: day-01: no seat after a panel layout or a Chrome drag, and GitHub Desktop brought to the wrong workspace

**What to build:** Kind: to classify, item by item (harness bug, drift or koko bug). Found by live run 2, run 7 (Issue 09): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-012204-831c5b3/report.md`, git 831c5b3 (Issue 36 merged), verdict FAIL in 121.4 s. Issue 36 held live: ⌃⌥⌘F1/F2 reach koko, and c7 and c9–c16 pass. build-01 had only its planned CHECK. These failures are left; the logs are in that run's `logs/` (`day-01.events.ndjson`, `harness.ndjson` with an `at` time per call).

A. **day01.c8 gh-brought-in.** Expected: GitHub Desktop, waiting in Workspace 2, joins Dev free at its frame when the step activates it while Dev is in build mode on the AW. Actual: "GitHub Desktop is free in workspace 1". Check where focus and build mode were at the `apps.activate` (step 6), and what the spec says an activation of a window from another workspace does during build mode (`docs/spec/build-mode-and-templates.md`; the panel's own text: "⌘Tab or a Dock click on a window from another workspace brings it here"). Then check what `apps.activate` does (`open -b`? AppleScript `activate`?) against a Dock click (P08 found they differ).
B. **day01.c18 claude-full and c19 halves-claude-left.** Claude's frame is right (no frame problem reported), but "workspace 1 zone 1 seats [], not [com.anthropic.claudefordesktop]". Steps 15–16 change Ai's layout from the panel (Full, then Halves). Check whether the spec seats an app when a layout change, rather than a snap, puts its window in a zone. If not, the expectation is drift; if it does, it is a koko bug. Also check whether Claude was ever seated in step 14 (c17).
C. **day01.c21, c22, c27 and c28: Chrome dragged into Ai's right half.**
   - c21: "2 overlay window(s) 300 ms after mouse-up".
   - c22: "workspace 1 zone 2 seats [], not [com.google.Chrome]", with Chrome's frame right.
   - c27/c28 follow: the seat never existed, so a new Chrome window stays free.
   
   Check the events log for the drag: did koko see a drop and a snap (a `drop` or `snap` line, `effects`)? Was Ai in build mode at the drop? Is a seat made by a snap outside build mode (spec)? Does the overlay outlive the mouse-up because koko never saw the button go up (the drag's last event, `kh mouse drag`'s timeline)?
D. **Leftovers.** "Chrome window 430760 the suite opened stays open: … did not close within 10 s" (Issue 36 widened the cap). Check how the teardown closes a suite Chrome window in the owner's Chrome (Issue 27), and why it takes longer than 10 s. For example, an AppleScript close of a window whose index changed, or a close sent while Chrome is not front.

For each item, in this Issue's Comments: the class, the evidence (log lines, spec line), and what was done.
- Harness bug or drift (koko behaves as its spec says): fix the scenario, fixtures or drivers, test first with the fakes.
- koko bug (koko breaks its spec): **do not change koko.** Write it up with the spec line and the code path, and leave that item for the owner. If any item is a koko bug, set `**Status:** needs-triage` when done, so the owner sees it.

Then Issue 09 runs again.

**Files:** e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts, e2e/scenarios/fixtures.ts, e2e/src/scenarios-test/fixtures.test.ts, e2e/src/scenarios-test/fakes.ts, e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/src/drivers/kh.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
