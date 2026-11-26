VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | p07-grab-points-per-app.ts:96 reads `moved` from the refusal's timeline (`sameRect` with 1 pt tolerance against `detail.start`). The fake drag (probe-bodies.test.ts:552) now puts the window back at `start` before it throws, the way kh's giveUp does (Mouse.swift:101-107), so the old after-frame read would give "nothing" and the test expecting "the window, behind the cursor" would fail. |
| 2 | major | resolved | `verifyDrag` accepts `tear_off` (line 84), keeps the grab facts, sets `refused`, `moved: "a new window N (a torn-off tab)"`, pushes `detail.window` into `made`, and returns before the second drag. kh's `tear_off` detail is `{window, timeline}` (Mouse.swift:143), with no `start`, so `start` falls back to `before`. That is correct. The test throws `tear_off` as kh does and checks the point, `refused`, `plans` length 1 and two Chrome closes. |
| 3 | major | resolved | The layer-0 before/after diff (`appWindows`, `ids`, `added`) is gone. Only kh's `tear_off` detail names a torn-off window. |
| 4 | major (owner's call) | rejection stands | The deferral is recorded in the Issue's Comments, as the previous review offered. The probe records the point, its role, the trailing and the `followAfter: 10` drag. Which point Issue 08 uses is for the owner to decide after the live run. |
| 5 | minor | resolved | Line 122 adds `.catch` into `"no answer: ..."`. The test "P07 keeps the facts of a grab that found no point when koko gives no state" checks that `point`, `frame` and `tried` survive. |
| 6 | minor | resolved | `tabTearOff` is `"yes: window N"` or `"no: the drag did not tear a tab off"` (line 126). Both tests assert it. |
| 7 | minor | resolved | The Issue's Comments now hold the P01 line: the canary part is built, and the scenario-press choice waits for the owner. |
| 8 | nit | resolved | The Issue has a `## Acceptance criteria` checklist. |

## Acceptance criteria

- [met] P07 records, for a grab that finds no point (GitHub Desktop, KokoBrain, WhatsApp), the window's frame, every candidate kh tried with its verdict, and koko's workspace for the window. — p07-grab-points-per-app.ts:118-122. The test "P07 records, for a grab that found no point..." and the new koko-silent test pass.
- [met] P07 records, for a drag that does not follow (Chrome, VS Code), the point's role, how the window trailed the cursor, and what moved (the window, or a torn-off tab window), then drags again with the follow checked at the last step. — `verifyDrag` lines 84-108 cover role, `lag`, timeline-based `moved` and the `followAfter: 10` re-drag. The run-1e test asserts all of them and `plans` `[undefined, 10]`.
- [met] P07 closes a torn-off tab window kh reports as `tear_off`. — line 93 pushes `detail.window` into `made`. Cleanup at line 141 closes it, and the test expects 2 Chrome closes.
- [met] VS Code's refusal is checked against Issue 22's one-step-behind rule. — work/29/discovery.md: x trailed by 10.2 pt against a slack of 8.1, so the refusal is correct. The fixes did not touch this.
- [met] P01 records, for each press, whether its hotkey line came in time, late or never, with the events-log lines around the press. — The fixes did not change this. The P01 test in probe-bodies.test.ts passes.
- [met] The hotkey canary posts its re-assert once more before `hotkeys_not_armed`; a lost scenario press still stops the run. — kh.ts canary retry. kh.test.ts passes (18 pass, 1 skip for the binary selftest, `.build/kh` not built here).
- [not met] The probes run again on the owner's Mac (`E2E_LIVE=1 bun run e2e:probe`): owner only. — Owner-only: it needs the owner's Mac and apps. No agent can run it.

## Checks run in this re-review

- `cd e2e && bun run typecheck` (bound 300 s): exit 0.
- `bun test src/probe/probe-bodies.test.ts src/probe/probe.test.ts` (300 s): 26 pass, 0 fail, exit 0.
- `bun test src/drivers/kh.test.ts src/drivers/wire.test.ts` (300 s): 18 pass, 1 skip, 0 fail, exit 0.
- Not run: the Swift typecheck and `scripts/lint.sh`. The fixes changed no Swift files, and the previous review ran both at this Swift state with exit 0. The full suite is deliver's to run.
- No command hit its bound (no exit 124).

## Findings

None open or new. The live run on the owner's Mac (criterion 7) is owner-only and does not block approval.
