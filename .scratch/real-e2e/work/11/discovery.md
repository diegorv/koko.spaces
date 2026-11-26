# 11 discovery: day-03, displays-01, afterCall and twoScreens

Repeats `work/10/` (DSL, fixtures, fakes, `--list`, lint, step kit). Only what differs is listed.

## Files that change (under `e2e/`)

- `src/oracles/frames.ts:50` (after `accordionRect`): `mapFrame(r, from, to)`, none exists. Tests in `frames.test.ts`.
- `scenarios/fixtures.ts:112-120` `ROLES` gains `whatsapp` (bound by bundle) and `chromeC` (`/koko-e2e-C/`); `WorkspaceFacts` gains `relaxed` (only zones, listed seats and members are checked: `checkFacts` :221-242); `afterCall` and `twoScreens` after `midday` (:505), with `devSplit(state)` (0.5 or 0.47, the planned splits).
- `src/scenarios-test/fakes.ts:41` `stateFile` takes `"after-call"`; `testdata/state-after-call.json` new (midday + WhatsApp in Call zone 2, Call hidden).
- New `scenarios/day/day-03-a-call.scenario.ts`, `scenarios/displays/displays-01-two-screens-all-day.scenario.ts`.
- Tests that assert changed lists: `scenario-list.test.ts`, `fixtures.test.ts`, `run.test.ts:69-80` (`--list`).

## Plan (test first, one commit each)

1. `mapFrame` → frames.test (the three named cases). 2. Roles, `relaxed`, `afterCall`, `twoScreens`, testdata → fixtures.test (the four named cases). 3. day-03 → scenario-list (checkpoints, whys, handledBy, asBuilt), run.test. 4. displays-01 → the same, and its last check is `twoScreens.holds()`. 5. Comments in the Issue: the rewritten checks, `--list`, what `twoScreens` and day-04 inherit.

## Defaults taken (the Issue's Comments settle the seats and the arrows)

- Seats (owner decision, Issue 10): c5 posts ⌃⌥⌘F2 on WhatsApp before Done; c6 keeps Ai zone 2's Chrome seat; c7 seats nothing in Call; c8 lands Chrome-A in Ai zone 2 at `Z(MB, HALVES[1])`; c9 likewise (the seat stays, so the send back is zoned, not free at a mapped frame); c10 only re-checks.
- day-03 step 9: `koko send 5 --window <chromeA>` (owner decision 2), then ⌃⌥⌘⇧1. c9's intermediate fact: Chrome-A free in Call on the AW at `mapFrame(Z(MB, HALVES[1]), V(MB), V(AW))` ±4.
- displays-01 steps 11 and 14 each post ⌃⌥⌘⇧→ once (with two displays → and ← both reach the other one). c11: MB shows Dev, Ai hidden and parked, the AW shows a filler (its number a fact). Step 14 then posts ⌃⌥⌘B on the MacBook, whose `previous` is Ai since step 11, so c15's "every window back at its frame" holds by the spec's rule, not by an undo.
- Steps 19 and 20 are `koko swap 4 --display <MB>` and `koko swap 4 --display <AW>`; their `why` names koko swap.
- `twoScreens` is relaxed for Ai and Web (zones, listed seats, members only) and checks Dev as `morning`'s Dev at 0.5 or 0.47. Call zone 1 empty is an extra check in both desks.
- day-03 `start`: `after("day-02", midday)` (zones-01 also leaves midday); displays-01: `after("day-03", twoScreens)`.

## Risks

- Nothing runs live (Issue 18). Which workspace fills the AW at step 11 and the MacBook at step 14 depends on whether Workspace 2 is empty on the day; the checks take it as a fact and day-04 may inherit an extra empty workspace.
- The fakes do not model `swap`, the move hotkey, drags or HUDs: the scenario bodies are checked by the lint, `--list`, the typecheck and the list tests, not run end to end.
