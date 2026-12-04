# Daily-use bug audit, 2026-12-04

**Status:** needs-triage

## Problem Statement

The owner uses koko spaces every day and wants to know which bugs in the code as it stands would cost them something in ordinary use: a window lost or unreachable, the desk on the wrong workspace, koko hung or not running, state or settings wiped. No list of such bugs existed that came from reading the real code, file by file, with each report checked against the specs and the tests.

A read of all 422 audited files (every file under Sources, the scripts, the CI workflows and actions, the package and bundle files, the native e2e helper and the non-test e2e harness code) produced 178 reports. After verification, 1 is a critical daily-use bug, 90 are corner cases or polish, and 66 were refuted. Seven of the corner cases were later left out when the Issues were written, because the code or the spec shows the behavior is deliberate or needs no fix.

The critical bug: closing the only window an app has in the shown workspace lets macOS hand that app's focus to a parked window of the same app, and koko switches the desk to that window's hidden workspace. In build mode the parked window is pulled into the workspace being built, and that change is saved.

## Solution

Fix the findings in 21 Issues, grouped by context so that one Issue covers the findings that share a subsystem and files. Issue 01 is the critical bug alone. Issues 02 to 15 cover the app, 16 and 17 the scripts and CI, 18 to 21 the e2e harness. Every Issue is `needs-triage`: the owner decides which ones to do.

From the owner's side, after the Issues they choose are done: closing a window never moves the desk, a switch stays where it was asked, scans stop piling up during a drag or while an app hangs, a hand-edit slip in settings.json or state.json never wipes or blocks anything, parked windows leave nothing on screen and come back on quit, and the support code (smoke scripts, CI, e2e harness) cleans up after itself when a step fails.

| Issue | Title | Blocked by | Findings |
| --- | --- | --- | --- |
| 01 | Closing a window keeps the desk where it is | none | 2 |
| 02 | Which activations of a parked window switch the desk | 01 | 3 |
| 03 | Scan requests coalesce instead of cancelling the scan in flight | none | 3 |
| 04 | state.json: no rewrite for a focus change, and safe reads of hand-edited values | none | 3 |
| 05 | Build mode and name prompt corner cases | none | 5 |
| 06 | A slip in a hand edit of settings.json costs only that entry | none | 3 |
| 07 | Parked windows leave no strip on screen, and stuck ones come back | none | 4 |
| 08 | Saved arrangements at a launch on other displays, and a waiting place's saved placement | none | 3 |
| 09 | Twin monitors, a dead rule UUID, comma slot names and a stale border | none | 4 |
| 10 | Watching heals after a failed macOS answer | none | 3 |
| 11 | CLI and command socket corner cases | none | 4 |
| 12 | Settings window changes act on the desk as it is now | none | 3 |
| 13 | A quick relaunch after Quit, the tccutil exit, a missed mouse-up and a fading HUD | none | 4 |
| 14 | Log lines that say what happened, and a move probe that puts the window back | none | 4 |
| 15 | A window minimized while it settles, and a zone that overlaps nothing | none | 2 |
| 16 | Smoke checks put the desk back and touch only their own windows | none | 7 |
| 17 | CI checks that pass on errors, a leaked signing key, and an install that can leave no app | none | 4 |
| 18 | kh helper corner cases in drags, typing, the desktop click and release | none | 5 |
| 19 | The e2e guard and registry fail closed | none | 3 |
| 20 | Probe run failure paths leave windows, build mode or prompts open and misreport answers | none | 8 |
| 21 | E2E harness corner cases in safety, restore and reports | none | 7 |

## User Stories

1. As an owner, I want closing the only window an app has in the shown workspace to leave that display on its workspace when macOS hands the app's focus to a parked window, so that my other windows do not vanish into a hidden workspace on every close (daily, both displays; single display tested in core, multi-display reasoned and listed under Manual checks). (Issue 01)
2. As an owner, I want the same close in build mode to leave the parked window a member of its own workspace, so that it is not pulled into the workspace I am building with a wrong 'brought into' HUD message. (Issue 01)
3. As an owner, I want an Accessibility focus change that names a parked window, whether posted late by an app now behind or caused by koko's own focus landing after a second switch, to leave the desk on the workspace I switched to (and in build mode to leave the window a member of its own workspace), so that I am not bounced back and my keyboard is not taken by another app. (Issue 02)
4. As an owner, I want the switch an app rule with switch or a window coming back from being left alone just made to stay, so that the scan's activation of the app that was in front does not undo it with a flicker. (Issue 02)
5. As an owner, I want a real ⌘Tab to a parked window to show its workspace even while an older activation's scan is still pending, so that the app does not hold the keyboard with its window parked off screen. (Issue 02)
6. As an owner, I want a burst of move and resize notifications (a drag, a live resize) to cost one scan in flight plus at most one follow-up, so that apps stop answering Accessibility reads whose results are thrown away and observations keep reaching the core during the gesture. (Issue 03)
7. As an owner, I want koko's own parks and restores of several windows of one app to stop restarting the scan once per move, so that a switch with a slow app is not slowed by koko's own scan restarts (filtering koko's own notifications stays out of scope). (Issue 03)
8. As an owner, I want an observation to land about every 3 s while an app hangs, even when I keep clicking in other apps, so that new windows join a workspace and a ⌘Tab to a parked window is not held back until the hang ends or I pause for 3 s. (Issue 03)
9. As an owner, I want koko to skip the state.json write when only the focus order, name prompt, pending desk re-assert, app rules, display profiles or active profile change, so that a cross-display click or a switch's activation no longer queues a redundant atomic write and delays the window moves. (Issue 04)
10. As an owner, I want a hand-edited state.json with a savedAt that is not an ISO 8601 string to read that saved arrangement's time as none, so that one bad time stamp costs only the time and not every workspace, variant and saved arrangement. (Issue 04)
11. As an owner, I want a state.json whose workspace has an activeVariant outside its variants (or no variants) to be set aside as state.json.bad and koko to start as on first launch, so that koko does not trap at every launch and leave hotkeys, the koko command and parked windows dead. (Issue 04)
12. As an owner, I want Esc at koko's own delete and overwrite alerts to cancel the alert and leave build mode on, so that I do not lose the panel and zones and a later Delete or Overwrite still works. (Issue 05)
13. As an owner, I want a template given to a hidden workspace during show all to put that workspace's windows in the new zones when I switch to it, so that no window sits outside its zone until I switch away and back. (Issue 05)
14. As an owner, I want the build-mode panel to move back to the top centre of the build display when that display's frame changes, so that it is never stranded on another display or partly off screen. (Issue 05)
15. As an owner, I want a name I am typing in the build-mode panel's name field to survive a rename made elsewhere, so that Return still gives the workspace the name I typed. (Issue 05)
16. As an owner, I want a name I am typing in a Rename... prompt to survive focus moving to another display, so that I do not have to retype it. (Issue 05)
17. As an owner, I want a wrong JSON type in focusBorderColor, focusBorderWidth, barTopInset or one template to cost only that value or that template, so that a typo in a hand edit does not set the whole settings.json aside and reset my hotkeys, templates, app rules and profiles. (Issue 06)
18. As an owner, I want a settings write to change only the entries it names and leave every other entry as the file holds it, even one koko could not read, so that a type slip in a profile or app rule is not turned into permanent loss by the next workspace creation, template save or border change. (Issue 06)
19. As an owner, I want a write over a settings.json that koko cannot decode to keep the old bytes in settings.json.bad first, so that a hand edit saved with broken JSON while koko runs is never lost without a copy. (Issue 06)
20. As an owner who keeps the Dock on a side of a display, I want a parked window to leave no strip beside the Dock at a bottom corner, so that switching workspaces never shows a piece of a hidden window. (Issue 07)
21. As an owner whose app answers a restore wider than asked, I want a parked window wider than koko recorded to be parked again for its real width at a left corner, so that no strip of it stays on the display. (Issue 07)
22. As an owner who presses a workspace hotkey from a native-fullscreen Space, I want a second press of the same hotkey to bring back windows stranded at their park points, so that I do not have to switch away and back to repair the desk. (Issue 07)
23. As an owner who quits koko, I want a window whose restore failed to be restored once more before koko writes the clean shutdown, so that a transient refusal does not leave the window parked while koko is quit. (Issue 07)
24. As an owner, I want a launch on a different display combination than the one koko quit on to apply that combination's saved arrangement (workspaces, variants, placements) and say so in the HUD, so that the next quit saves the desk I saw applied and does not overwrite the saved arrangement with an unapplied one. (Issue 08)
25. As an owner, I want a same-boot relaunch on another display set to restore every shown window to its placement for the new display configuration, so that windows are not left at their old frames and the next scan does not overwrite their free placements or leave zoned windows outside their zones. (Issue 08)
26. As an owner, I want applying a saved arrangement to bring back the saved placement of each waiting or provisional place, so that a window that fills the place later goes to the saved zone, as displays.md and ADR-0015 promise. (Issue 08)
27. As an owner with two identical monitors, I want the partial unplug of the left one documented and pinned by a test, so that the spec states which workspace the right monitor shows until the left one is back. (Issue 09)
28. As an owner, I want `koko display-rule add-uuid` to refuse a UUID another rule of the same profile already lists, so that an ok reply never hides an entry that can never match. (Issue 09)
29. As an owner with a comma in a slot name, I want a saved arrangement that is not connected to read with that slot as one display and list the workspace it showed, so that the Displays page shows the real arrangement. (Issue 09)
30. As an owner, I want the focus border to stay around its window when the main display's height changes, so that the outline never sits off the window after a resolution change. (Issue 09)
31. As an owner, I want an app notification that macOS refused while the app was still launching to be registered again on the app's next scan, so that ⌘` between two windows of that app keeps the front window right for ⌃⌥⌘⇧ plus a digit and for ⌃⌥⌘ plus F1 to F9. (Issue 10)
32. As an owner, I want a window the app still lists to stay watched when its id read fails once, so that its move and close notifications are not dropped until the next scan. (Issue 10)
33. As an owner, I want a failed on-screen window list read to count as no answer, so that the event log never shows a false `stacking display <key>: none` line for each display. (Issue 10)
34. As an owner, I want a reply that koko sent but this koko cannot read to say so, with exit 69 and no "koko is not responding", so that a script does not retry a command the app already ran and create a second workspace. (Issue 11)
35. As an owner, I want a `-h` or `--help` after `--` to be an operand on every command, so that `koko switch -- -h` reaches a workspace named `-h` instead of printing help. (Issue 11)
36. As an owner, I want a workspace, variant or template name that holds a line break or another control character refused before any connection, so that no name breaks the menu bar label or the status menu. (Issue 11)
37. As an owner, I want a local client that drips its request line or drains its reply slowly dropped after 2 s in all, so that it cannot make every other koko call end in "koko is not responding". (Issue 11)
38. As an owner, I want Replace… to say so in red when the connected displays or the profile changed while its alert was open, so that I do not believe a save went through when nothing was saved. (Issue 12)
39. As an owner, I want a refusal that arrives late to never show after a newer change I made on another control, so that red text under a control always belongs to my latest change. (Issue 12)
40. As an owner, I want Arrange on Screen… to find the display showing the workspace when the request runs, and to change nothing when none shows it, so that build mode never starts on a workspace I did not pick. (Issue 12)
41. As an owner, I want a koko opened right after Quit to wait for the quitting copy and then start, so that hotkeys, zones and `koko` are not left dead until I open it a second time. (Issue 13)
42. As an owner, I want the log to say that `tccutil` started and what exit status it ended with, at error when it is not 0, so that I am not misled while debugging a permission loop. (Issue 13)
43. As an owner, I want a drag whose mouse-up macOS swallowed to end at the next flags read with the window dropped as for a real release, so that the zone overlay does not stay up and the deferred joins do not wait for my next click. (Issue 13)
44. As an owner, I want a HUD message that arrives while the previous one fades to stay visible for its full 2.2 s, so that I do not miss a message like "No workspace 9". (Issue 13)
45. As an owner, I want a move cut short by an Accessibility revocation logged as a cancelled-by-revocation notice instead of a failed effect, so that the day file does not report a failed park for a window that may have been parked anyway. (Issue 14)
46. As an owner, I want the setWaitingPlaceSettings log line to name all six waiting-place values by their settings.json keys, so that after hand-editing fillFrameTolerance or a restore-burst key I can read the value koko uses in the log. (Issue 14)
47. As an owner, I want the Debug "Move the front window" probe to try once more to put the window back when its write back is refused, so that a failed probe does not leave the window 20 pt to the right. (Issue 14)
48. As an owner, I want a record appended after a torn day-file line to start on its own line, so that a torn line costs only itself and the good record shows in koko log. (Issue 14)
49. As an owner, I want a window that koko refused at first sight, I minimized within 5 seconds and I restored later as a standard window to be decided afresh, so that it becomes a managed window and follows my workspaces instead of staying visible everywhere. (Issue 15)
50. As an owner, I want a window whose zone overlaps no zone of a template or hand-edited variant I apply to keep its place as a free placement, and its old zone's seats to be dropped, so that it does not jump into zone 1 (ADR-0012) and zone placements never name a zone the layout lacks. (Issue 15)
51. As an owner, I want windows that a smoke check moved aside to go back to their frames when the check fails or is stopped with Ctrl-C, so that an interrupted run never leaves my windows shifted left. (Issue 16)
52. As an owner, I want an app the smoke launched to be quit when its window check fails and it shows no window, so that a failed setup leaves no stray running app. (Issue 16)
53. As an owner, I want the smoke never to launch Terminal or iTerm and so never to drive or close a window a launch restored, so that my restored terminal session is not moved between workspaces and closed at teardown. (Issue 16)
54. As an owner, I want teardown to skip quitting a launched app that shows a window I opened during the run, so that I lose no window or unsaved content. (Issue 16)
55. As an owner, I want the parking check to put the second display back at its starting origin and workspace when it stops early, so that I do not fix both by hand. (Issue 16)
56. As an owner, I want setup to press Return only after koko's New workspace prompt is open, so that no keystroke lands in my frontmost app when the hotkey does not reach koko. (Issue 16)
57. As an owner, I want the smoke's record of its windows (owned.json) written so that a Ctrl-C mid-write cannot corrupt it, so that teardown can always close the smoke's windows and quit its apps. (Issue 16)
58. As an owner, I want the Privacy check to fail when its scan root is missing or a pattern is an invalid regex, so that a renamed Sources folder or a typo cannot turn the privacy gate into a silent pass. (Issue 17)
59. As an owner, I want the nightly publish to fail instead of marking an older build Latest when `gh release list` errors, so that the README's latest Nightly link never serves an older build. (Issue 17)
60. As an owner, I want scripts/install.sh to copy the new app beside the installed one and swap it in only after the copy is complete, so that a full disk or a Ctrl-C never leaves /Applications/koko.spaces.app missing or partial. (Issue 17)
61. As an owner, I want a failed certificate import to still remove the decoded .p12 and the signing keychain, so that signing key material does not stay on a possibly persistent runner. (Issue 17)
62. As an owner, I want kh to refuse a drag whose two shift phases land on the same dragged step, so that a scenario never loses a shift hold in silence and still exits 0. (Issue 18)
63. As an owner, I want a keys text that fails or is refused part way to name how many characters went out, so that the run report can say what the prompt field holds. (Issue 18)
64. As an owner, I want kh mouse click --desktop to refuse a point on the Dock's window, so that a desktop click never activates an app through its Dock icon, Herdr and T3 Code included. (Issue 18)
65. As an owner, I want what kh holds down and its release to be serialized, so that a SIGTERM never leaves a mouse button or modifier down because it landed between a post and its record. (Issue 18)
66. As an owner, I want a failed release-all after a failed input to abort the run, so that no further input is posted while a modifier may still be held. (Issue 18)
67. As an owner, I want the e2e guard to take agent-desktop's verb from the first argument, so that a flag's value such as `--app snapshot` can never be read as an allowed verb. (Issue 19)
68. As an owner, I want the registry to hand Herdr's and T3 Code's pids and window ids to the guard, so that the guard's second layer refuses `kh app activate` and `kh windows focus` on them even if the first layer changes. (Issue 19)
69. As an owner, I want a failed or timed-out `ps -A` at preflight to stop the run, so that the desk check for Herdr and T3 Code never starts from an empty snapshot. (Issue 19)
70. As an owner, I want a failed put-back of an owner window to leave a line under "Owner windows moved and put back" in probed.md, so that I know which window is still where the probe left it. (Issue 20)
71. As an owner, I want P03 to answer false when every `kh app unsaved` read failed and to count only the instances that answered, so that probed.md never claims a measurement that did not happen. (Issue 20)
72. As an owner, I want the Chrome window that a P07 tab tear-off creates to be registered as a suite window and closed at cleanup, so that no stray window is left in my Chrome after a probe run. (Issue 20)
73. As an owner, I want P08 and P04 to leave build mode (⌃⌥⌘M while the panel is shown) when a step fails after entering it, so that later probes do not run in build mode. (Issue 20)
74. As an owner, I want P13 to send Esc to a "New workspace" prompt it left open, so that later probes' keys never land in it. (Issue 20)
75. As an owner, I want P14 and X3 to close the first KokoE2EWindow when the second fails to open, so that no sink window stays on the desk for the rest of the run. (Issue 20)
76. As an owner, I want P04 to try a second way out when the Delete alert's Cancel has no ref or its click fails, and to record deleteCancelledByAx false with the reason, so that the alert does not stay on screen. (Issue 20)
77. As an owner, I want X4 to return no answer when it has no seeded bar inset, so that the report does not show a measured mismatch that was never measured. (Issue 20)
78. As an owner, I want a koko the e2e suite launched to be recorded as suite-launched as soon as its process exists, so that `bun run e2e:restore` can quit it and recover koko's files and defaults after a hard kill during the ready wait. (Issue 21)
79. As an owner, I want `takeLock` to read the harness start time before it makes `pending/`, so that one failed `ps` call does not leave `pending/` without a lock and block every later run until `e2e:restore`. (Issue 21)
80. As an owner, I want a quit poll that sees an owner app exit between its pid read and its unsaved read to return `{ quit: true }`, so that a quit that worked does not fail the step. (Issue 21)
81. As an owner, I want the report to say the events log stream ended when `log stream` dies mid-run, so that a CHECK does not blame koko for not handling the input. (Issue 21)
82. As an owner, I want the teardown to say the wait budget for relaunched apps was spent when an app was never waited for, so that the line does not claim the app showed no window. (Issue 21)
83. As an owner, I want a failed cleanup after a failed body to show in the error message, with the body's own error still the one thrown, so that a probe's cleanup failure leaves a trace. (Issue 21)
84. As an owner, I want the fake desk to place a sent window as free when the target workspace lacks the seat's zone number, so that re-homing self-tests never compare against a zone placement with a null zone. (Issue 21)

## Implementation Decisions

- One Issue per context, not per finding. Findings that share a subsystem and files are fixed in one branch, because relay-lite never runs two Issues whose `**Files:**` paths overlap.
- Issue 01 holds the critical bug alone, so it can be done first and judged on its own. Issue 02 touches the same activation flow and is blocked by 01. No other Issue is blocked.
- Many Issues still overlap in a few shared files (the Engine, the effect dispatcher, the spec pages). They are independent in behavior and run one after another under the overlap rule; the order among them does not matter.
- Each fix follows the existing split: rules about what the desk should be go in the pure core (the workspace state reducer); timing, retries, files, sockets and Accessibility calls go in the platform layer; the app shell only shows models.
- Runtime-only fields a fix adds to the workspace state stay out of state.json and out of the runtime state change comparison, so a fix never adds a state.json write.
- No migration of state.json or settings.json. A fix that changes what those files accept keeps reading the current shape; koko is not in real use by others and its files can be rebuilt.
- A fix that changes documented behavior updates the matching spec page in the same Issue. Deliberate behavior that a report called a bug stays as it is and is listed under Out of Scope.
- Multiple displays: the owner has not hand-tested them. Each Issue says, per behavior, whether it was reasoned for a single display, for multiple displays only, or for both, and puts multi-display confirmation under its manual checks.

## Testing Decisions

- Every fix is test-first: a test that reproduces the finding and fails before the change, named in the Issue's acceptance criteria, then the smallest change that makes it pass.
- Tests assert external behavior only: for the core, the state and effects that result from a sequence of events; for the platform layer, what the Engine does through its fakes (window system, files, clock); for the CLI, replies and exit codes. No test reaches into private state.
- The seams already exist and no new one is proposed. Core rules are tested through the workspace state's event handling, as the activation, switch, relaunch and display change tests already do. Engine behavior is tested through the Engine with the fake window system, as the dispatch, observing and every-display tests do. Settings and state files are tested through the codec tests and the live settings file tests. Harness code is tested with the existing bun tests beside each module.
- A few Issues add a small fake or a new test file where none exists for that module (the Accessibility watcher, the TCC entry resetter, the left mouse button, the smoke script helpers, the recovery scope). Each is listed in that Issue's `**Files:**` line.
- Checks that need a real desk (the macOS focus handoff on close, native fullscreen Spaces, a Dock on the side, a second display) are manual checks in the Issue, never acceptance criteria. Where a runnable e2e scenario covers the change, the Issue names it on its `E2E:` line for the owner's sign-off after merge.
- The existing tests of each touched area keep passing unchanged, unless the Issue says which test changes and why.

## Out of Scope

- Reproducing any finding on a running Mac. Every verdict comes from reading the code path, the specs and the tests.
- Auditing the tests themselves and the e2e scenarios. They were read as reference only.
- Findings left out when the Issues were written, with the reason:
  - Issue 04: Source finding 4 (a hand edit of variant names during an uncertain variant mirror blocks state.json writes until relaunch, Engine+VariantRecovery.swift:131): dropped. Confirmed in code that settleUncertainMirror (Engine+VariantRecovery.swift:119-139) returns false on a third disk definition and warns with the HUD 'Relaunch to reconcile the two files'. It is a deliberate fail-closed guard of the variant mirror, documented in docs/spec/persistence-and-recovery.md (variant mirror recovery section). It needs a failed settings write and then a hand edit of variant definitions in that window, and the audit's own fix sketch was 'none required'.
  - Issue 09: Display.slot is live-only and not part of the revision (ReadModel.swift:381): the spec says this on purpose (docs/spec/displays.md, slots section: "the slot itself is not part of the revision"; a slot change moves the revision only through a workspace preference). The mutation commands address displays by key, ordinal or focused, not by slot, so no command acts on a stale slot. Not a defect to fix.
  - Issue 09: Workspace move or swap leaves the source display's previous equal to the workspace it now shows (WorkspaceState+MoveWorkspace.swift:57): confirmed in code, but leaving `source`'s previous untouched is a documented rule (the doc comment of `moveWorkspaceToDisplay`) pinned by MoveWorkspaceTests ("a move sets the destination's previous and leaves the source's previous and returning alone", line 403). The effect is one no-op press of the back hotkey, healed by the next switch, and changing the rule is a design decision, not a corner fix. Also not display identity, rules, names or border, so it does not belong in this Issue.
  - Issue 10: Final setEnhancedUserInterface(true) is not retried if it fails: theoretical and cosmetic. Confirmed in AccessibilityFailure.perform (:31-42) that every step runs, so the closing set-on is always attempted. Only an app that answers the earlier steps and then stalls past the 1 s timeout leaves the flag off, and the flag only makes windows animate more. The Issue states this in a short 'Not in this Issue' paragraph.
  - Issue 11: start() never re-listens after the listener thread exits on its own: kept as an explicit Out of scope paragraph, not dropped silently. The code at LiveCommandSocketServer.swift:197-208 and KokoSpacesApp.swift:114 confirms the mechanism, but no trigger is known and no test reaches it without a new seam.
  - Issue 21: Failed payload prepare leaves prepared-* staging copies in pending/ (e2e/src/safety/restore-payloads.ts:92): the source's own fix sketch says none is needed. The leftover is a small copy under pending/ that the restore keeps as evidence by design, the original backup is untouched, and a retry never overwrites it. Disk-only effect, so it stays out of the Issue.
- The 66 refuted reports. They are listed, with the code or test that refutes each, in `tmp/daily-use-audit-2026-12-04/findings.md` (not tracked by git).
- Performance measurement. The scan findings of Issue 03 describe extra work the code does; how much it slows a real desk was not measured.

## Further Notes

- The premise of the critical bug, that macOS hands an app's focus to its parked window when its focused window closes, is inferred from the minimize case the core already handles and from a public report of the same handoff in another window manager that parks windows off screen. It was not hand-checked here; Issue 01 lists that check first under its manual checks.
- The verification was strict by design: a report stayed critical only if two independent checks could build a concrete, code-checked path that ordinary use hits. That keeps false alarms out, and it may have graded a real problem as a corner case.
- How often an owner meets each finding (daily, weekly, rare, theoretical) is stated per finding in its Issue. Only Issues 01, 03, 04 and 05 hold a finding met daily or weekly.
- The full verified findings, with scenarios, fix sketches and verifier reasoning, are in `tmp/daily-use-audit-2026-12-04/findings.md` and `audit.json` (not tracked by git).
