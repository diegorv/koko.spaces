# 12 discovery: day-04, zones-02 and afterNotes

Repeats `work/11/` (DSL, fixtures, fakes, `--list`, lint, step kit). Only what differs is listed.

## Files that change (under `e2e/`)

- `scenarios/fixtures.ts:16-38`: `SIXTY_FORTY`, `PRIORITY`, `WRITING` next to `HALVES`/`FULL`, and the `"e2e Writing"` row of `SEED_TEMPLATES`. `:112-123` `ROLES` gains `kokobrain` and `todoist`; `:351` `appWindow` takes them too. After `afterCall` (:563): `afterNotes`, with a template check (`koko templates` lists Writing) its `holds` adds to `checkFacts`.
- `src/scenarios-test/fakes.ts`: `stateFile` takes `"after-notes"`; the fake koko answers `templates` (built-ins + seeded + saved) and `save` (no revision move), and knows "60 / 40" and "Priority".
- `testdata/state-after-notes.json` new (after-call + Notes on the MacBook, Claude moved there, KokoBrain and Todoist).
- New `scenarios/day/day-04-notes-on-the-laptop.scenario.ts`, `scenarios/zones/zones-02-rearranging-by-hand.scenario.ts`.
- Tests that assert changed lists: `fixtures.test.ts`, `scenario-list.test.ts`, `run.test.ts:69-80` (`--list`).

## Plan (test first, one commit each)

1. Seed row, roles, `afterNotes`, fakes, testdata → fixtures.test (the three named cases). 2. day-04 → scenario-list (checkpoints, whys, handledBy, asBuilt), run.test. 3. zones-02 → the same; its last check is `afterNotes.holds()`. 4. Comments in the Issue: the rewritten checks and `--list`.

## Defaults taken (the Issue's Comments settle the seats and the crossings)

- Seats (owner decision, Issue 10): every seat the story needs is made inside build mode. Step 2 and step 6: ⌃⌥⌘M, focus, zone key, Done. Step 8: ⌃⌥⌘F1 on Claude before Done. Step 9: ⌃⌥⌘M, focus Todoist, ⌃⌥⌘F3, Done. `afterNotes.build` seats with `koko zone … --seat`.
- day04.c4: a send keeps the seat, so Ai zone 1 still seats Claude (asBuilt "Seats"). `afterNotes` Ai: zone 1 empty, still seating Claude; its holds test rejects "Ai not seating Claude" instead of "Ai still seating Claude".
- zones-02 is outside build mode (`koko new` enters none), so no drop or key seats: every Term seat check becomes "Term seats nothing".
- Step 1: P06 has the status item off every display and the suite has no status-menu press, so ⌃⌥⌘N on the MacBook stands in for "New Workspace"; c1 is CHECK with the reason (as day01.c1).
- KokoBrain and Todoist opening on the AW are brought by `koko send 6` (Issue 33 rule), then focused and zoned.
- Todoist's quit goes through `apps.ensureNotRunning` (day-02's Claude pattern); an owner Todoist that fails its check makes c13 and c14 INFO.
- zones-02 delete: `koko delete Term --yes --into 6 --display <MB>` (the driver requires `--into`).
- VS Code's v4 and Finder's f1 come from Issue 05's recipes (`vscode-v4`, `finder-f1` folders in runTmp), not a bare `code -n`.

## Risks

- Nothing runs live (Issue 18). The fakes model no build-mode seating, drags, HUDs, cycles or quits, so the scenario bodies are checked by the lint, `--list`, the typecheck and the list tests.
- fixtures.ts gains more than the Issue's File notes name (the template constants, two roles, `appWindow`'s union, a template check): recorded in the Comments, as Issues 10 and 11 did.
