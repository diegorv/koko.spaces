VERDICT: CHANGES_REQUESTED

## Acceptance criteria

The Issue has no `- [ ]` checklist. I judged the branch against the asks in its "What to build" prose, item by item:

- P07 GitHub Desktop, KokoBrain, WhatsApp null point: P07 now records `frame`, `tried` and `koko` (workspace, shown) when a grab finds no point (p07-grab-points-per-app.ts:113-118, test "P07 records, for a grab that found no point..."). This is met as a recording step. The cause still waits for the live run.
- P07 Chrome "record the point's role and what moved (the window, or a new torn-off tab window)": role is recorded. `moved` is wrong for a trailing window, and a real tear-off is not recorded (findings 1, 2). Not met.
- P07 Chrome "pick a point that moves the window": not built. The build only drags the same point again with `followAfter: 10` (finding 4). Not met.
- P07 VS Code against Issue 22's rule: checked in work/29/discovery.md. kh's refusal is correct under the rule (x trailed by 10.2 pt against a slack of 8.1). Met.
- P01 "record the events-log lines of the 3 s around it": `presses[mode][i].came` and `.lines` cover 1 s before the press to the end of its wait (2 s, or 3 s after a miss). Test "P01 records, for each press...". Met.
- P01 canary retries once before `hotkeys_not_armed`: kh.ts:217-223, plus the new kh.test.ts test and the changed "no line for two posts" test. Met.
- P01 scenario press that is lost still stops the run (D1 §4): `press` with `expectLine` is untouched. Met.
- P01 choice between the two options in the Issue's Comments: the Issue makes this conditional on "if the key is lost", which only the live run can show. Not recorded yet, and it is the owner's to make.
- Re-run on the owner's Mac (`E2E_LIVE=1 bun run e2e:probe`): owner-only. Not done.

## Checks run in this review

- `swift build --build-tests && scripts/lint.sh` (under the runner, 540 s): exit 0.
- `cd e2e && bun run typecheck` (300 s): exit 0.
- `bun test src/probe/probe-bodies.test.ts src/drivers/kh.test.ts src/drivers/wire.test.ts` (300 s): 35 pass, 1 skip (the kh selftest through the binary: `.build/kh` is not built in the worktree), 0 fail.
- `bun test src/probe/probe.test.ts` (300 s): 8 pass, 0 fail.
- My test verdict rests on these four files. No command hit its bound (no exit 124). The full suite is deliver's to run.

## Findings

1. **major**, e2e/src/probe/probes/p07-grab-points-per-app.ts:92. `moved` reads the window's frame after kh has already dragged it back. On any refusal, kh's `giveUp` (e2e/native/kh/Mouse.swift:101-103) posts `leftMouseDragged` at `o.from`, then `leftMouseUp` at `o.from`. A window that trailed the cursor (Chrome at −7,+1 by step 3 in run 1e) ends back near `before`, and koko may also re-tile it into its zone. `sameRect(after, before)` then gives `"nothing"`, even though the timeline shows the window moving. The test cannot catch this, because its fake drag (probe-bodies.test.ts:543) leaves the window at `moved` and never drags it back the way real kh does. Fix: derive `moved` from the refusal's timeline (any entry whose `frame` differs from `start` by more than 1 pt means "the window, behind the cursor"). Make the fake drag put the frame back before it throws, so the test fails on the current code.
2. **major**, e2e/src/probe/probes/p07-grab-points-per-app.ts:84. A real Chrome tear-off is never recorded. kh catches a torn-off tab itself: it checks every step's on-screen list for a new window of the target pid and refuses with `tear_off` and detail `{ window, timeline }` (Mouse.swift:141-143). That check runs before the follow check in the same step. `verifyDrag` rethrows every code except `window_not_following`, so a tab-strip tear-off ends up as `"no answer: kh refused (tear_off)..."`. The grab facts (point, role) are lost, the torn-off window is never added to `made`, and cleanup leaves it open. The torn-off test (probe-bodies.test.ts:544, 580) fakes a combination kh cannot produce: `window_not_following` plus a new window. Fix: handle `tear_off` in `verifyDrag`. Record `moved: "a new window <detail.window> ... (a torn-off tab)"`, keep the grab facts, and add `detail.window` to the cleanup list. Change the fake to throw `tear_off` as kh does.
3. **major**, e2e/src/probe/probes/p07-grab-points-per-app.ts:89,94. The before/after diff of the pid's layer-0 windows can close an owner window. The suite's Chrome window lives in the owner's Chrome process (same pid). Because kh already refuses `tear_off` for any new window seen during the drag (finding 2), anything this diff finds after a `window_not_following` is a window that appeared after kh's last check. In practice that is the owner's (a Chrome window or popup opened meanwhile). It is pushed into `made` with the owner's pid and lstart, so `closeWindow`'s `stillSame` check passes and cleanup closes it. P07 `touches` only `owner-read`. Fix: drop the diff and take the torn-off id from kh's `tear_off` detail only (finding 2).
4. **major**, e2e/src/probe/probes/p07-grab-points-per-app.ts:95-103. "Pick a point that moves the window" (Issue item 1, Chrome) is not built. The second drag uses the same point and only moves the follow check to the last step. If it follows, that shows the point works late, but nothing tells Issue 08 to drag with `followAfter`. If it does not follow, no other point is tried. The build report defers this to a Swift change, but the Issue gives no deferral. Fix: either try kh's other candidates (or a point below the tab strip) in TS when the follow check fails, or record in the Issue's Comments that the pick waits for the facts from the live run, so the owner accepts the deferral.
5. **minor**, e2e/src/probe/probes/p07-grab-points-per-app.ts:117. `kokoPlace` calls `ctx.koko.state()` without a catch. If koko does not answer, grabOne's `.catch` replaces the whole fact with `"no answer: ..."`, and the `point`, `tried` and `frame` just collected are lost. These are the facts this Issue exists to gather. Fix: `out.koko = await kokoPlace(ctx, w.id).catch((e) => \`no answer: ${errorText(e)}\`)`.
6. **minor**, e2e/src/probe/probes/p07-grab-points-per-app.ts:121. `tabTearOff` still says "not exercised: the suite's Chrome window has one tab, so a tab-strip drag moves the window". The new code and the P07 `records` text now report torn-off tabs from that same drag. Fix: once finding 2 is fixed, make the line agree with what is recorded (for example, set it from the `tear_off` outcome).
7. **minor**, .scratch/real-e2e/issues/29-p07-misses-github-desktop-and-chrome-and-p01-misses-a-hotkey-in-both-modes.md (Comments). The P01 choice ("canary retry" vs "report the miss rate") is not in the Comments, and the build report says no line was written. The Issue makes the choice conditional on the key being lost, which needs the owner's live run. Fix: add a Comments line saying the canary's part is built and the scenario-press choice waits for the owner after the live run.
8. **nit**, .scratch/real-e2e/work/29/review.md:1. `relay review-lint` fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/29-p07-misses-github-desktop-and-chrome-and-p01-misses-a-hotkey-in-both-modes.md` (exit 1). The Issue has no `- [ ]` checklist, so the review cannot have one either. Fix: add a `## Acceptance criteria` checklist to the Issue before the re-review.

## Resolution

Fix commit e66f7072 (code and tests); the Issue and this file in the commit after it.

1. Fixed (e66f7072). `moved` now comes from the refusal's timeline: a frame more than 1 pt from the start means "the window, behind the cursor". The fake drag puts the window back before it throws, as kh's giveUp does; the test failed on the old code.
2. Fixed (e66f7072). `verifyDrag` handles `tear_off`: it keeps the grab facts, records `refused: "tear_off"` and `moved: "a new window N (a torn-off tab)"`, adds `detail.window` to `made` so cleanup closes it, and does not drag again. The fake now throws `tear_off` after opening the new window.
3. Fixed (e66f7072). The before/after diff of the pid's layer-0 windows is gone; only kh's `tear_off` detail names a torn-off window.
4. Not built in TS; deferral recorded in the Issue's Comments (this review offered that option). kh's `tried` list stops at the first safe candidate, so there are no other candidates to try from TS, and dragging an unvetted point of Chrome's window could press a control. The probe records the point, its role, the trailing, and whether the drag with `followAfter` 10 followed; the pick waits for the live run and the owner.
5. Fixed (e66f7072). `kokoPlace` has a `.catch` into `"no answer: ..."`; new test "P07 keeps the facts of a grab that found no point when koko gives no state".
6. Fixed (e66f7072). `tabTearOff` is `"yes: window N"` after a `tear_off` and `"no: the drag did not tear a tab off"` otherwise.
7. Fixed (Issue Comments): the canary part is built and the scenario-press choice waits for the owner after the live run.
8. Fixed: the Issue has a `## Acceptance criteria` checklist. This review's own criteria list is prose; the re-review can use the Issue's checklist.

Targeted checks run after the fix: `bun test src/probe/probe-bodies.test.ts src/probe/probe.test.ts` 26 pass, 0 fail (exit 0); `bun run typecheck` exit 0.

