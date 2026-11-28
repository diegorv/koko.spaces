# Issue 33 discovery

Repeats Issue 08's day-01 (`.scratch/real-e2e/work/08`); only the three cross-display moves change.

## Files that change

- `e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts`
  - :434 step 5 (VS Code to Dev on the AW): `moveOnto` → `koko send 3 --window <key>`; c7's fact names the send.
  - :826 step 13 (Claude to Ai on the MacBook): `moveOnto` → `koko send 1 --window <key>`; `claudeHow` text.
  - :937 step 15 (Chrome-A to Ai): `moveOnto` → `koko send 1 --window <key>`; c20's fact text (:965).
  - :29 drop the `moveOnto` import; the three `why`s gain the "if it opens on …, I send it … with koko send" sentence.
- `e2e/scenarios/fixtures.ts:627-634` remove `moveOnto` (no other user).
- `e2e/src/scenarios-test/fakes.ts:164-198` fake kh gains `setFrame`, which models koko's put-back
  (docs/spec/displays.md, "A shown window seen centred on another display with no koko drag of it … is put back").
- `e2e/src/scenarios-test/fixtures.test.ts` new tests that run day-01 steps 5, 13 and 15 on FakeRun.
- `e2e/src/scenarios-test/scenario-list.test.ts:97,107,110` the three `why` strings it asserts.

## Plan

1. Fake kh `setFrame` (records `kh setFrame <id>`, keeps the old frame when the new centre is on another
   display than the window's) and three red tests: each step, with its window opening on the other display,
   must send it by CLI (`run.mutations()`), never AX-move it across, and end in the right workspace.
2. Replace the three `moveOnto` calls with `koko.send`, keep the `joins` wait, remove `moveOnto`.
3. Update the `why`s and the scenario-list test; comment on step 5 citing displays.md (the cheap "note").

## Prior art

- `morning.build` (fixtures.ts:425-433) already sends VS Code / Chrome / Claude by `koko send` when they open
  on the wrong display; its test in fixtures.test.ts:45 is the shape to copy (FakeRun, `opensOn`, `mutations()`).

## Defaults taken

- CLI for all three: none of steps 5, 13, 15 has an "I drag it" story (zone key, app, app).
- The steps' `driver` fields stay (hotkey, app, app): the send is the step's setup, not its gesture.
  "only its driver changes" read as the means that brings the window across.
- The "AX move is put back" item is a code comment citing displays.md, not a new checkpoint: a new check
  would change the checkpoint list and add live time.

## Risks

- A real `koko send` to the other display's shown workspace places the window free there (as morning.build
  relies on); c7/c17/c20 expect free, so no change there. Not checked live in this step.
