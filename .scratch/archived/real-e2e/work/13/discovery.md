# 13 discovery: presets-01, presets-02, presets-04, coding and ownerSplit

Repeats `work/12/` (DSL, fixtures, fakes, `--list`, lint, step kit, Comments listing each rewritten check). Only what differs is listed.

## Files that change (under `e2e/`)

- `scenarios/fixtures.ts:16-54`: `THIRDS`, and `{ name: "e2e Dev 47", zones: splitAt(0.47), accordions: [{ zone: 2, direction: "vertical" }] }` in `SEED_TEMPLATES`. `:669-680` `devSplit` takes 0.47 within 0.003 (Issue's default), and `WorkspaceFacts.zoneTolerance` accepts Dev's zones that near the plan while the frames still come from the plan, so `twoScreens` takes a dragged 0.4712. New: `gatherPick`, the desks `coding` and `ownerSplit` after `twoScreens`.
- `src/scenarios-test/fakes.ts:42`: `stateFile` takes `"coding"` and `"owner-split"`.
- New: `testdata/state-coding.json` (midday without Ai's Focus), `testdata/state-owner-split.json` (coding with Dev at 0.47 | 0.53), the three scenarios under `scenarios/presets/`, `src/scenarios-test/presets.test.ts`.
- Tests asserting changed lists: `src/run.test.ts:69-80` (`--list`), `src/safety/seed.test.ts:5-17` (five seeded templates).

## Plan (test first, one commit each)

1. presets.test.ts: SEED_TEMPLATES, the rects and `gatherPick`, holds and build of the desks → red; then fixtures, fakes, testdata → green.
2. The lint, `--list` and the three build cases → red; then the three scenario files, run.test.ts → green.
3. The Issue's Comments: every rewritten check, old → new, and the `--list` output.

## Defaults taken (the owner's seat decision in the Issue's Comments settles most)

- presets-01 steps 1-2 run inside build mode (⌃⌥⌘M, ⇧-drag, ⌃⌥⌘F2, Done): the story needs "the seat goes last", so the ⇧-drop removes VS Code's seat and the zone key seats it last, as c1/c2 say.
- Gather, as built (`docs/spec/build-mode-and-templates.md`, "Seats", explicit-seats decision 3): ⌃⌥⌘L gathers nothing, a gather is asked for and touches no seat. Step 8 becomes ⌃⌥⌘L, then ⌃⌥⌘M, the panel's Gather, Done; c8 also records that the ⌃⌥⌘L alone left Chrome-B in Web. c8 "Web zone 1 no longer seats Chrome" → still seats Chrome. c10: the send home lands Chrome-B in Web zone 1 (its seat), parked, not free. c11: Chrome-B fills the AW, not free at its pre-send frame. c12: ⌃⌥⌘F1 changes nothing (unchanged, `putFrontWindowInZone 1`). The Works-as-built line of c8/c11 becomes "Seats: which app goes in which zone" (a gather and a send keep the seat; the seat catches the window sent home).
- `coding.build` gives Web Full and seats Chrome-B with `--seat` (as `midday`): c11/c12 need Web Full, and the seat is what c8/c10 judge.
- presets-02 steps 6-7: the context menu is not drivable (P04.contextMenu answered false; the desktop driver has no right-click, kh no control-click) and there is no template-rename CLI. c5 and c6 are CHECK with that reason, the template stays "Code split"; c6 still judges that nothing moved and the list is unchanged.
- "Save is disabled" is not readable (no AXEnabled in kh or the snapshot): c2 presses Save by AX and judges that the prompt stays and the count is unchanged, plus the red text by `kh windows texts`.
- CLI forms as shipped: `template`, `variant`, `variant-add`, `seat` take `--workspace`; `delete` needs `--into` (the workspace the AW showed before). Setup zones that a check reads as a seat use `--seat` (presets-02 step 3, presets-04 step 1).
- presets-04 starts `after("displays-01", …)`: the scenario before order 16 that exists; any running desk holds.

## Risks

- Nothing runs live (Issue 18); the fakes model no build mode, drags, HUD, gather or cycles, so the scenario bodies are checked by the lint, `--list`, the typecheck and the list tests only.
- P07 has no VS Code title-bar or edge grab: steps 1, 3, 4 and presets-02 step 5 take the CHECK "drag not exercised" path when kh finds no point live.
