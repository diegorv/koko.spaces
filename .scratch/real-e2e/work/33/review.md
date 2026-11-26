VERDICT: APPROVED

Review of `git diff main...HEAD` (9561e816, 6ceecec5, 19ad2ecf) on branch
`issue/33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back`.

## Acceptance criteria

## What the Issue asks, checked one by one

The Issue file has no `- [ ]` checklist, so the checklist above has no lines. I checked the asks in its
"Change" paragraph instead:

- **Every `moveOnto` in day-01 (lines 434, 826, 937) brings the window across the way the spec allows.** Met.
  Step 5 (`day-01-morning-the-coding-desk.scenario.ts:438-442`) sends with `koko send 3 --window <key>`,
  step 13 (`:831-835`) with `koko send 1`, and step 15 (`:943-947`) with `koko send 1`, all through the new
  `sendTo` helper (`:182-186`), which fails the step with koko's error code and message. `grep -rn moveOnto e2e`
  finds nothing. `docs/spec/send-and-hotkeys.md` "Sending to the workspace another display shows" says a send
  to the workspace another display shows restores the window there, free unless that workspace seats its app.
  At steps 5, 13 and 15 the target zone seats nothing yet (day-01 starts from `fresh`, which seats nothing;
  c7, c18 and c19 add the seats later), so c7, c17 and c20 can still expect "free" and then "zone".
- **Prefer the CLI where the story is not "I drag it", and say which in each step's `why`.** Met. The three
  stories are the zone key, an app opening and an app opening. Each `why` now ends with "… I send it to <ws>
  with koko send", and `scenario-list.test.ts:98,107,110` asserts the new strings.
- **Remove `moveOnto` if nothing uses it.** Met. It is gone from `e2e/scenarios/fixtures.ts` and from day-01's
  import. tsc and the Swift build plus lint pass, so the removal leaves no orphan the checks see.
- **Each changed step keeps its checkpoint; only its driver changes.** Met. c7, c17 and c20 keep their names,
  expectations and verdicts; only their fact texts change from "moved … by AX" to "sent to … by koko send".
  The `driver` fields stay `hotkey`, `app` and `app`. I agree with the build's reading: the send is setup and
  the step's gesture is unchanged, and `src/static/scenario-lint.test.ts` passes on the real scenarios.
- **A check, or a note on the step, that an AX move alone is put back, citing displays.md, if cheap.** Met, as
  a note. Each of the three steps has a comment citing `docs/spec/displays.md`, "A window moved to another
  display" (`:439-440`, `:832`, `:944`). The fake kh's `setFrame` (`fakes.ts:205-217`) puts back an AX move
  that would centre a tracked window on another display, so the new tests catch any return to an AX crossing.
- **Test first, fake koko.** Met. I checked out 6ceecec5 (tests only) in a temporary worktree and ran
  `bun test src/scenarios-test/fixtures.test.ts`: 8 pass, 3 fail, with the live run's own errors ("VS Code did
  not join Dev after it was moved onto the AW", "Claude did not join Ai after it was moved onto the MacBook",
  "Chrome did not join Ai after it was moved onto the MacBook"). At HEAD all three pass. The tests also assert
  `run.mutations()` is exactly the one send and that `run.calls` has no `kh setFrame` for steps 5 and 13, so
  they would still fail if a step went back to moving the window by AX.
- **Then Issue 09 runs again.** Owner-only: it needs the live Mac run after the merge. It is not a criterion of
  this branch.

## Checks I ran (at HEAD unless noted)

- `bun test src/scenarios-test/fixtures.test.ts src/scenarios-test/scenario-list.test.ts src/static/scenario-lint.test.ts`
  (in `e2e/`): exit 0, 21 pass, 0 fail. My test verdict rests on these three files. `fixtures.test.ts` is the
  only user of `fakes.ts`, and `scenario-lint.test.ts` lints the real day-01 scenario.
- The same `fixtures.test.ts` at 6ceecec5: exit 1, 8 pass, 3 fail (the red run above).
- Typecheck: `swift build --build-tests && scripts/lint.sh`: exit 0. `bun run typecheck` (tsc, in `e2e/`): exit 0.
- No command was stopped by the bounded runner (no exit 124).
- The full suite was not run here; deliver runs it.

## Findings

1. minor — `e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts:826-829`. Step 13's hidden-workspace
   branch still sends inline with `koko.send(1, w.key)` and its own error text, which drops koko's message.
   The new `sendTo` helper sits right beside it and includes the message. Fix: call `sendTo(t, 1, w.key)`
   there too, so the step's two sends fail the same way. Optional; the code predates this branch.
2. minor (owner-only) — `e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts:441,834,946`. No live
   run on the Mac has checked a real `koko send` to the workspace the other display shows (the window landing
   free there, then `joins` within 3 s, and step 13's `#N observed` wait after the send). The fake models the
   send without koko's mapped-frame restore. Fix: none on this branch; the Issue 09 re-run covers it.
3. nit — `e2e/src/scenarios-test/fixtures.test.ts:166-167`. The describe comment "live run 2, run 3 failed
   step 5 that way" tells the session's history. Fix: cite Issue 33 or the displays.md rule alone, or keep it
   to match the "live run 2" comment style `fakes.ts` already uses.
4. nit — `.scratch/real-e2e/issues/33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back.md:1`.
   `relay review-lint` fails on this review with "relay: no acceptance criteria in
   .scratch/real-e2e/issues/33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back.md"
   (exit 1). The Issue has no `- [ ]` checklist, so the review's checklist cannot have any lines. Fix: none on
   this branch; deliver should note it, and `review-ticks` will find no criteria to tick.

## Resolution

- Finding 1 (minor): fixed. Step 13's hidden-workspace branch now calls `sendTo(t, 1, w.key)`, so both of the step's sends fail with koko's code and message.
- Finding 2 (minor, owner-only): not fixed on this branch, as the finding says. It needs a live Mac run; the Issue 09 re-run after the merge covers it.
- Finding 3 (nit): fixed, comment only. The describe comment now cites the displays.md rule and Issue 33 instead of the run history.
- not fixed (nit): `.scratch/real-e2e/issues/33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back.md:1`. `relay review-lint` fails on this review with "relay: no acceptance criteria in .scratch/real-e2e/issues/33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back.md" (exit 1). The Issue has no `- [ ]` checklist, so the review's checklist cannot have any lines. Fix: none on this branch; deliver should note it, and `review-ticks` will find no criteria to tick.
