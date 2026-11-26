# 13: presets-01, presets-02 and presets-04: variants, seats and my own templates

**What to build:** three scenario files for the presets family (owner decision 3: "presets" means variants with seats, and the owner's own templates), two desks added to `e2e/scenarios/fixtures.ts`, one seeded template, and their self-tests.

- **presets-01** "The coding desk gets a review layout that pulls Chrome in, then goes back" (catalogue order 8, `full`). On Dev (AW): VS Code ⇧-dragged out of the stack and put back (the seat goes last), the owner's real split where GitHub Desktop just fits (R1 §3.7), a "review" variant made in the build panel that seats Chrome, ⌃⌥⌘L gathers Chrome-B from the hidden Web workspace but never Chrome-A from the workspace the MacBook shows, ⌃⌥⌘L back, Chrome-B sent home and made full again in Web.
- **presets-02** "My own templates: save the code split, use it on the laptop, rename, overwrite" (order 9, `full`). Save Dev's split as "Code split", the taken-name rule, apply it to a Research workspace on the MacBook, magnet a divider to 2/3, rename to "Two pane", overwrite it with the new zones, back to Ai.
- **presets-04** "Planning in thirds" (order 16, `full`, tag `corners`). A Plan workspace on the AW with a seatless "spread" variant made before any window; the Thirds tile remaps Halves (right half to the third third, D2-06); Full, then ⌃⌥⌘L spreads the three windows oldest first (DWG-19, D5-09), and back and forth by memory.

Each scenario declares `story`, `catches`, `start` (`holds()` plus `build()`), steps with an owner-worded `why` and a driver, named checkpoints, `never`, `mayMove` and `leaves` (spec, Scenario DSL and report; D1 §5). Workspace numbers are read from `koko state` by name, never hardcoded. The step lists below are the contract; frames are computed at run time.

**Files:** e2e/scenarios/presets/presets-01-review-layout.scenario.ts, e2e/scenarios/presets/presets-02-my-own-templates.scenario.ts, e2e/scenarios/presets/presets-04-planning-in-thirds.scenario.ts, e2e/scenarios/fixtures.ts, e2e/src/scenarios-test/presets.test.ts, e2e/src/scenarios-test/testdata/state-coding.json, e2e/src/scenarios-test/testdata/state-owner-split.json

**File notes:** New files: the three scenarios, `presets.test.ts` and the two testdata states. `fixtures.ts` (Issue 08) gains the desks `coding` and `ownerSplit` in its `{ name, facts, holds(t, ctx), build(t, ctx) }` shape, and one `SEED_TEMPLATES` entry. The tests use Issue 08's `scenarios-test/fakes.ts`.

**Blocked by:** 09

**Status:** resolved

**Notes:**

- Spec: `.scratch/real-e2e/spec.md` sections Owner decisions (1, 3, 11, 12, 15), Oracles, Settle, Safety, Scenario DSL and report, Scenario catalogue (rows 8, 9, 16 and the R1 §3 variations), Corrections (R2), Switch rule, Verification model. Designs: `work/design/D5-presets.md` S-PRE-01, 02, 04, 07, 08, 09 and its "Shared notation"; `work/design/D2-day-zero-and-build.md` S-D2-06. Reviews: `work/review/R1-realism.md` §1 rows S-PRE-01..09 and S-D2-06, §3.7; `work/review/R2-correctness.md` B14, B15, B17, B18, B21, F4, F5, F7 and 1b (Divider, Seats, Gather, Variants, Template remap). Behaviour: `docs/spec/build-mode-and-templates.md` "Variants", "Seats: which app goes in which zone", "Saving the zones as your own template", "Renaming and overwriting your templates", "Choosing a template"; `docs/spec/zone-resize.md` (magnet stops 1/4, 1/3, 1/2, 2/3, 3/4, taken when strictly closer than 0.02).
- Never run `bun run e2e` without `--list` here. `E2E_LIVE` is never set in a relay build. Live behaviour is checked by live run 3 (Issue 18).
- Names this Issue builds on, from merged code (read it first and use what shipped): Issue 01's data DSL (`scenario({ … steps: [{ text, driver, why, run, checks }] })`, `Check.kind: "unchanged"` with `handledBy`, `asBuilt`, `after(id, { holds, build })`); Issue 03's koko driver and `oracles/state|join|frames|events|desk`; Issue 04's `kh keys|mouse|windows|displays` (⇧ held as a real key, edge drags, AX frames, focus, close); Issue 05's `apps.launch|newWindow|activate|reopen|closeWindow` (Chrome windows `koko-e2e-<name>` in the throwaway profile, Finder windows on `<runTmp>/finder-<name>`) and `desktop.menu|panel|press|shot`; Issue 07's `e2e/probed.md` and `app-catalog.probed.ts`; Issue 08's `fixtures.ts` (`morning`: Ai on the MacBook with Claude in zone 1 and Chrome-A in zone 2; Dev on the AW with Herdr in zone 1 and GitHub Desktop + the suite's VS Code window in a ↕ zone 2; `SEED_TEMPLATES` with "e2e Dev ↕") and `scenarios-test/fakes.ts`.
- Geometry (spec Oracles): every expected rect is `kh displays` visible frame minus the seeded `barTopInset`, times fractions from the harness's built-in template table or from the drag plan in this Issue. koko's own fractions are read only to check koko's belief against the plan. Accordion frames come from `frames.ts` (step = min(p, max((side − 120)/(n − 1), 0)), stack order by ascending window key, parked members counted; R2 B14). Tolerance ±2 pt native (Chrome, Finder, Herdr), ±4 pt Electron (VS Code, GitHub Desktop) after a stable-frame wait; dividers ±0.003 of the plan; a magnet stop ±1e-4.
- An app whose probed minimum width exceeds its zone (Chrome on a 640 pt third, if probed so): expect the zone's x, y and height, width = the minimum, and an `announce` line; the checkpoint is CHECK "minimum from probe", never FAIL.
- Keys: a hotkey step first runs `koko focus <key>` on a suite window of the target display and polls `focusedDisplay` and `kh` focus until both match (R2 C5). Herdr is never focused or clicked; it moves only by koko. Prompt names go in as the probe says works (`prompt.input`: AX value or pid-posted text, after `kh` confirms koko's text field has focus); buttons (Add, Save, Rename, Overwrite, Cancel, Done) are pressed through AX. No Return or Esc is ever posted.
- Waits: a mutation waits for the revision to move or for a named events line, then for the checked frames to hold still. A divider drop that the magnet may answer with no zone change waits on the `#n pointer … effects k` line of the mouse-up (R2 B15).
- Probe facts, read by key from `app-catalog.probed.ts` and `e2e/probed.md` (a missing one makes that step's checks CHECK "probe fact missing: <key>", never a guessed value): P04 (the build panel's names: tiles, "New variant…", "Save as template…", variant buttons, tile context menus by AXShowMenu or the control-click fallback, the prompts and the overwrite alert), P05 (HUD by AX), P07 (grab points: VS Code's title bar, the edge inset for VS Code, GitHub Desktop and Chrome), P09 (Chrome's minimum width), P13 (how a name reaches koko's prompt, called `prompt.input` below), P14 (drop accuracy near the magnet), X1 (⇧ as a real key), X3 (focus latency), X5 (`pointer` lines per drag).
- HUD (R2 B17, B18): when the probe says AX reads the HUD, match one line inside the HUD text, "<App> doesn't fit its zone: W × H pt in w × h", numbers from the run; otherwise the checkpoint passes on the `announce on <screen>` line plus a screenshot, and the report says the text was not read.
- Default taken: R1 §3.7 runs on Dev's first variant, so Dev keeps the owner's real split (0.47 | 0.53) for the rest of the day. Later scenarios read Dev's split from `koko state` and accept 0.5 (rebuilt) or 0.47 (carried) within 0.003; the `coding` and `ownerSplit` desks record which.
- Default taken: `presets-02`'s `build()` needs that split without a drag, so this Issue adds `{ name: "e2e Dev 47", zones: (0,0,0.47,1) and (0.47,0,0.53,1), accordions: [{ zone: 2, direction: "vertical" }] }` to `SEED_TEMPLATES` (owner decision 11: seeded templates serve `--only` rebuilds).
- Default taken: the review variant keeps Dev's split and its ↕ mark, and Chrome joins the right stack (R1 C5; GitHub Desktop still fits). Its zone 2 holds three windows: y offsets 0/30/60, height = zone h − 60.

**presets-01 (start: the `coding` desk).** `holds()`: the AW shows "Dev", which has exactly one variant ("Variant 1", active, two zones split at 0.5 or 0.47, zone 2 `vertical`), Herdr in zone 1, GitHub Desktop and exactly one VS Code window (the suite's) in zone 2. The MacBook shows "Ai" with Chrome-A shown in a zone. A hidden "Web" holds Chrome-B, parked. `build()`: `morning.build`, then `koko new --name Web --display <AW>`, Chrome-B (`koko-e2e-B`), `koko send <web> --window <B>`, `koko zone 1 --window <B>`, `koko switch <dev> --display <AW>`. At start the run records `gatherPick`: the parked, not left-alone Chrome window with the lowest window key in any hidden workspace (R2 1b, Gather), and the keys of Chrome-A and Chrome-B.
1. ⇧-drag VS Code's title bar 400 pt left, onto Herdr's half (kh mouse with a real ⇧ key-down held from before mouse-down to after mouse-up, R2 F4). Why: "I pull VS Code out of the stack for a moment to read it beside the terminal."
   - `presets01.c1 vscode-free`: VS Code is free in Dev at its start frame moved by the drag delta ±4; Dev zone 2 apps = [com.github.GitHubClient]; GitHub Desktop alone fills zone 2 ±4.
2. ⌃⌥⌘F2 on VS Code. Why: "back into the stack."
   - `presets01.c2 reseat-goes-last`: zone 2 apps = [GitHubClient, VSCode]; both windows at their ↕ frames in key order.
3. Drag the left edge of the front stack window (grabbed at the probed inset, mid-height) to fraction 0.53 of the AW's width. Why: "I give the terminal a bit more room."
   - `presets01.c3 ghd-does-not-fit`: zone 1 fraction within 0.003 of 0.53 (0.03 from the magnet); a HUD line names GitHub Desktop with w = round(0.47 × AW width); GitHub Desktop's frame holds still 3 s (no move loop).
4. Drag the same edge to 0.47. Why: "too far: my usual split gives the stack a little more than half, and GitHub Desktop just fits."
   - `presets01.c4 ghd-fits`: fraction within 0.003 of 0.47; stack windows at the ↕ frames of a zone (0.47..1); GitHub Desktop width ≥ 956; no `announce` line from the mouse-up's `pointer` line (positive control) through the next 2 s window-id scan.
5. ⌃⌥⌘M on the AW, "New variant…": the prompt shows the pre-fill "Variant 2" selected; enter "review", press Add, then Done. Why: "a review layout for PR time, a copy of my coding desk."
   - `presets01.c5 review-is-a-copy`: Dev variants [Variant 1, review], review active, its zones and marks equal Variant 1's; the revision moved (positive control) and no AX frame on either display moved more than 1 pt.
6. `koko seat com.google.Chrome 2 --display <AW>` (CLI: no gesture can seat an app with no window here). Why: "the PR page belongs in the review stack."
   - `presets01.c6 chrome-seated-in-review`: review zone 2 apps end with com.google.Chrome; Variant 1's seats unchanged; the reply's revision moved and no window moved.
7. ⌃⌥⌘L. Why: "CI is still running: back to coding for now."
   - `presets01.c7 back-to-coding`: Variant 1 active; Herdr and the 2-window stack at their c4 frames; Dev has no Chrome member; the `hotkey cycleVariant` line is the positive control for "nothing gathered".
8. ⌃⌥⌘L. Why: "CI is green: the review starts."
   - `presets01.c8 review-gathers-chrome`: exactly one Chrome window joined Dev, `gatherPick` (Chrome-B on a normal desk), placed in zone 2 at the 3-window ↕ frames in key order; Chrome-A is still in Ai at its frame (never from the workspace another display shows; when Chrome-A's key is the higher one, the "even with the lower key" part is INFO "not exercised"); `kh` focus is the same as before the press (a gather focuses nothing); Web lists no Chrome-B and Web zone 1 no longer seats Chrome.
9. ⌃⌥⌘L. Why: "review done, back to coding."
   - `presets01.c9 gathered-chrome-stays`: Variant 1 active; Chrome-B is still a Dev member in zone 2, so the stack holds three windows at their ↕ frames.
10. ⌃⌥⌘⇧<web> on Chrome-B. Why: "the PR page goes back to the docs workspace."
   - `presets01.c10 chrome-home`: Chrome-B is a Web member, free and parked (no part inside any display's visible frame); Dev's stack is back to two at the c4 frames; review zone 2 still seats Chrome (a send unseats only the arrangement in use).
11. ⌃⌥⌘<web> on the AW. Why: "I check the page landed in the docs workspace."
   - `presets01.c11 chrome-free-in-web`: the AW shows Web; Chrome-B is free at its pre-send frame ±2, not full (Web lost its seat in step 8).
12. ⌃⌥⌘F1 on Chrome-B. Why: "full again, as I keep the docs."
   - `presets01.c12 web-seat-back`: Chrome-B fills the AW's visible frame ±2; Web zone 1 apps = [com.google.Chrome].
13. ⌃⌥⌘B on the AW. Why: "back to code."
   - `presets01.c13 dev-back`: the AW shows Dev on Variant 1 with Herdr and the stack at the c4 frames; Chrome-B is parked.
- Works as built: c9, "Leaving review keeps the gathered Chrome in Dev's stack", `docs/spec/build-mode-and-templates.md#variants` ("When every zone is taken, the window goes to the zone that overlaps its zone most … sharing it"). c8/c11, "A gather removes Chrome's seat in the workspace it came from", `#seats-which-app-goes-in-which-zone` ("Removing … a gather").
- Never: a key, click or focus on Herdr; quitting GitHub Desktop; any step moving Ai's windows (Ai frames are compared before and after). `mayMove`: herdr, github-desktop. Leaves: Dev on the AW, Variant 1 at 0.47 with ↕ [GitHub Desktop, VS Code]; variant "review" (copy, plus Chrome seated in zone 2); Web hidden with Chrome-B full and seated; Ai untouched.

**presets-02 (start: the `ownerSplit` desk).** `holds()`: the AW shows Dev, its active variant split at 0.47 ±0.003 with zone 2 `vertical`; the MacBook shows Ai; no template named "Code split" or "Two pane". `build()`: `morning.build`, then `koko template "e2e Dev 47" --display <AW>`.
1. ⌃⌥⌘M on the AW, "Save as template…": the prompt "Save as template" is pre-filled "Dev" and the whole text is selected (`AXSelectedTextRange`); enter "Code split", press Save. Why: "I keep my coding split to reuse it."
   - `presets02.c1 template-saved`: `koko templates` = the seven built-ins in order (Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority), the seeded templates, then "Code split" last with zones 0.47 | 0.53 and zone 2 vertical; its `settings.json` entry has exactly the keys name, zones, accordions; settings.json was rewritten (positive control) and no window moved.
2. "Save as template…" again, enter "code SPLIT"; then Cancel and Done. Why: "I mistype a name I already used."
   - `presets02.c2 name-taken`: Save is disabled and "Another template has this name." is present (AX) before Cancel; the template count is unchanged after.
3. Setup (CLI): `koko new --name Research --display <MB>` (number from the reply), a Finder window (`apps.newWindow("finder", "research")`) and Chrome-R (`koko-e2e-research`), each `koko send <research> --window`, then `koko zone 1 --window <Finder>` and `koko zone 2 --window <Chrome-R>`. Why: "a research desk on the laptop; making it is not the point." Gate: both zoned in Halves.
4. ⌃⌥⌘M on the MacBook, tile "Code split", Done. Why: "the same split for research."
   - `presets02.c3 split-on-laptop`: Research zones 0.47 | 0.53 with zone 2 vertical; Finder at the MacBook's (0..0.47) rect ±2 (about 691 pt wide, not 902); Chrome-R alone fills the ↕ zone 2 ±2; Research seats [finder] | [Chrome] (no herdr, VSCode or GitHubClient travelled); Dev's zones and every AW frame unchanged ±1.
5. Drag Chrome-R's left edge to fraction 0.66. Why: "the file list needs more room."
   - `presets02.c4 magnet-two-thirds`: zone 1 = 2/3 ±1e-4; Finder about 980 pt wide ±2.
6. ⌃⌥⌘M, context menu on "Code split", "Rename…": the prompt "Rename template" is pre-filled "Code split"; enter "Two pane", press Rename. Why: "a better name."
   - `presets02.c5 renamed-in-place`: "Two pane" sits at the place "Code split" had, zones still 0.47 | 0.53, zone 2 vertical.
7. Context menu on "Two pane", "Overwrite with These Zones…"; the alert reads "Overwrite “Two pane” with these zones?"; press Overwrite, then Done. Why: "the template should match what I have now."
   - `presets02.c6 overwritten`: "Two pane" zones 2/3 | 1/3, zone 2 vertical, same place, count unchanged; settings.json rewritten (positive control) and no window moved; Dev's zones unchanged.
8. ⌃⌥⌘B on the MacBook. Why: "research done, back to Ai."
   - `presets02.c7 back-to-ai`: the MacBook shows Ai with its windows at their frames from before step 3 ±2; Research's windows are parked.
- Works as built: none. Never: Esc while an alert is open; a context menu on a built-in tile (R1 cut). Leaves: template "Two pane"; Research hidden on the MacBook (Finder zone 1 at 2/3, Chrome-R zone 2 ↕).

**presets-04 (start: any running desk).** `holds()`: koko is ready, the AW shows a workspace, and a number from 1 to 9 is free. `build()`: `morning.build`.
1. Setup (CLI, the variant is made before any window): `koko new --name Plan --display <AW>`, `koko variant-add spread --display <AW>`, `koko template Thirds --display <AW>`, `koko variant "Variant 1" --display <AW>`; then Chrome-P (`koko-e2e-plan`) and Finder-P (`finder-plan`), each sent to Plan in that order, and `koko zone 1 --window <Chrome-P>`, `koko zone 2 --window <Finder-P>`. Why: "a planning desk on the big screen." Gate: Plan variants [Variant 1, spread], Variant 1 active, spread's zones are thirds and seat nothing.
2. ⌃⌥⌘M on the AW, tile "Thirds", Done. Why: "I need a third column for the tasks."
   - `presets04.c1 thirds-remap`: Plan's zones are thirds; Chrome-P in zone 1 (the AW's 0..1/3 rect), Finder-P in zone 3 (2/3..1), zone 2 empty; seats moved likewise ([Chrome] | [] | [finder]).
3. Setup: Finder-Q (`finder-plan-tasks`) sent to Plan, `koko zone 2 --window <Finder-Q>`. Why: "the task list goes in the middle."
   - `presets04.c2 middle-filled`: Finder-Q at the 1/3..2/3 rect ±2.
4. ⌃⌥⌘M, tile "Full", Done. Why: "one page at a time, all three big."
   - `presets04.c3 all-full`: one zone; the three windows at the AW's visible frame ±2.
5. ⌃⌥⌘L. Why: "spread them again with the variant I made before any window was here."
   - `presets04.c4 spread-oldest-first`: in the order the setup sent them, Chrome-P, Finder-P, Finder-Q are in zones 1, 2 and 3 at the thirds rects ±2; no two share a zone; spread seats nothing (a spread records no seat).
6. ⌃⌥⌘L, then ⌃⌥⌘L. Why: "full to read, then spread to compare."
   - `presets04.c5 full-by-memory`: after the first press all three fill the AW.
   - `presets04.c6 spread-by-memory`: after the second, the c4 frames ±2.
7. Cleanup: close the three windows (AX close), `koko delete <plan> --yes --display <AW>`. Gate: the AW shows the workspace it showed before step 1 at its frames ±2.
- Works as built: none. Leaves: the desk as it found it.

Test first (each fails before the change):
- `presets.test.ts "the presets scenarios pass the scenario lint"`: ids presets-01, presets-02, presets-04 match their file names; each step has a driver and a why; each checkpoint name is unique and of the form `presetsNN.cK name`; every "nothing moved" checkpoint names its positive control.
- `"--list prints presets-01, presets-02 and presets-04 with their tags"`: `full` on all three, `corners` on presets-04 only, family tag `presets`.
- `"presets-01 build() sends the expected CLI calls against a fake koko driver"`, the same for presets-02 (ends with `template "e2e Dev 47"`) and presets-04 (only `morning.build`): the recorded argv list, in order, every display-scoped call with `--display`.
- `"holds() accepts the canned start desk and names what is missing"` for each scenario: passes on `testdata/state-coding.json` (presets-01), `state-owner-split.json` (presets-02) and the `morning` testdata (presets-04); fails, naming the fact, when Dev has two variants, when Chrome-B is not in Web, when Dev's split is 0.4 (presets-02), when no number is free (presets-04).
- `"the expected rects follow the plan, not koko"`: pure functions give, for the canned AW (−242, −996, 1920, 996), zone 1 width 0.47 × 1920 ± 0, a 3-window ↕ stack at y −996/−966/−936 with height 936, MacBook thirds and 0.47 | 0.53 rects from (0, 87, 1470, 803), and `gatherPick` = the lowest-key parked Chrome of a hidden workspace in a canned state with Chrome-A shown and two parked Chrome windows.
- `"SEED_TEMPLATES holds e2e Dev 47"`: the fresh settings the harness writes include it with zone 2 vertical, and Issue 08's `fixtures.test.ts` still passes.

- [x] Test first: every case above fails before the change and passes after.
- [x] The three scenario files and the `coding` and `ownerSplit` desks exist with the steps, checkpoints, Works-as-built lines (spec anchors as written above), `never`, `mayMove` and `leaves` of this Issue.
- [x] No checkpoint computes an expected rect from koko's `visibleFrame` or koko's fractions; the desks and scenarios take the rects from `kh displays`, the seeded inset and the plan.
- [x] Every probe fact is read by key from `app-catalog.probed.ts` or `e2e/probed.md`, and a missing one gives CHECK with its key.
- [x] No `sleep` outside `core/poll.ts` (the existing no-sleep self-test passes).
- [x] `cd e2e && bun test && bun run typecheck` passes, and `bun run e2e --list` prints the three ids.

## Comments

- 2026-11-26, owner decision (made on Issue 10, applies here): **follow koko as built for seats.** Outside build mode no drop, zone key (⌃⌥⌘F1–F9), `koko zone` without `--seat`, free placement, send or crossing changes a seat (`docs/spec/build-mode-and-templates.md`, "Seats: which app goes in which zone"; `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:125-127`, `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:45-47`; `Tests/KokoCoreTests/SeatsTests.swift`). Where this Issue expects a seat to appear or go outside build mode, the builder rewrites the check to koko's behaviour: the seat stays, or none is made. Where the story needs the seat, do the placement inside build mode (enter it, place, Done), and setup builds use `koko zone … --seat`. Each changed check is listed in this Issue's Comments with its old and new expectation. Nothing changes in koko.
- 2026-11-26, build (relay): the checks rewritten to koko as built (the seat decision above, and its Gather rule in `docs/spec/build-mode-and-templates.md`, "Seats": "It gathers nothing (explicit-seats decision 3, 2026-11-25)"), each old → new.
  - presets-01 steps 1-2: the ⇧-drag and ⌃⌥⌘F2 run inside build mode (⌃⌥⌘M first, Done after the key), so "the seat goes last" holds as the Issue says: c1 zone 2 holds and seats [GitHubClient], c2 seats [GitHubClient, VSCode]. With no title-bar grab, c1 is CHECK and c2 CHECK "the seat order was not exercised".
  - presets-01 step 8: "⌃⌥⌘L gathers Chrome-B" → ⌃⌥⌘L (gathers nothing, recorded), then ⌃⌥⌘M, the panel's Gather, Done; driver `panel`. c8 also requires Chrome-B still in Web after the ⌃⌥⌘L alone and a Gather button in the panel.
  - presets01.c8: "Web zone 1 no longer seats Chrome" → Web zone 1 still seats Chrome (a gather touches no seat). Its Works-as-built line becomes `#Seats: which app goes in which zone`.
  - presets01.c10: "Chrome-B free and parked in Web" → in Web zone 1 (its seat catches a window that joins by a send), parked. "a send unseats only the arrangement in use" → a send changes no seat: review still seats Chrome last and Variant 1's seats are as in c6.
  - presets01.c11: "free at its pre-send frame ±2, not full" → fills the AW (Web's Full zone 1), asBuilt `#Seats: which app goes in which zone` in place of "A gather removes Chrome's seat".
  - presets01.c12: ⌃⌥⌘F1 changes nothing (Chrome-B is in zone 1 already): kind `unchanged` with `putFrontWindowInZone 1`; Web zone 1 seats [Chrome] as the Issue says. The names c11 `chrome-free-in-web` and c12 `web-seat-back` are kept as the contract.
  - presets-02 step 3 and presets-04 step 1: the setup zones use `--seat`, which c3 and c1 judge.
- 2026-11-26, build: what could not be driven, and the defaults taken.
  - presets02.c5 and c6: the template context menu is not drivable (P04 `contextMenu` answered false; the desktop driver has no AXShowMenu press, kh no control-click; no template-rename CLI). Both are CHECK with that reason; c6 still FAILs when a window moved, the template count changed or Dev's zones moved. The template stays "Code split" until then.
  - presets02.c2: Save's enabled state is not in kh's or the snapshot's AX read, so Save is pressed by AX and the check judges that the prompt stays open and the count is unchanged, plus "Another template has this name." in `kh windows texts`.
  - presets-04 step 7 gets a check, `presets04.c7 desk-as-found` (the gate), since the lint wants a check on the last step, and an owner-worded why ("planning is done: the big screen goes back to how I found it."). Its delete is `koko delete <plan> --yes --into <the workspace the AW showed before> --display <AW>`: the CLI requires `--into`.
  - presets-04 starts `after("displays-01", …)`: the scenario before catalogue order 16 that exists. `--list` puts it right after displays-01's file order; presets-01 and presets-02 follow zones-02.
  - CLI forms as shipped: `template`, `variant`, `variant-add` and `seat` take `--workspace`, not `--display` (explicit-cli Issue 07).
  - `coding.build` also applies Full to Web (as `midday`), since c11 and c12 judge Chrome-B filling the AW.
- 2026-11-26, build: what the build adds beyond the Issue's lists.
  - `fixtures.ts`: `THIRDS`; `gatherPick`; the shared step helpers `cli`, `shownAt`, `openInto`, `parkedProblems`; `WorkspaceFacts.zoneTolerance`, so Dev's split is accepted within 0.003 of the plan while its frames still come from the plan (each off by at most the points koko's zone is); `devSplit` returns 0.47 within 0.003 of it (it took 0.47 only when exact).
  - `src/run.test.ts` (`--list`) and `src/safety/seed.test.ts` (five seeded templates) change with the new rows.
- `bun run e2e --list` at the build (the presets rows):
  ```
  presets-04	Planning in thirds: Halves → Thirds remap; a variant made before any window spreads them	tags: presets,full,corners	start: after displays-01
  presets-01	The coding desk gets a review layout that pulls Chrome in, then goes back	tags: presets,full	start: after zones-02
  presets-02	My own templates: save the code split, use it on the laptop, rename, overwrite	tags: presets,full	start: after presets-01
  ```
- 2026-11-26, fix (relay): presets01.c8: "`kh` focus is the same as before the press" → Chrome-B is never the focused window after the Gather or Done; a focus change from the panel is recorded as a fact (review 13, finding 3).
- 2026-11-26, fix (relay): presets02.c5 and c6 stay CHECK. Issue 41 holds the context-menu driver that makes them drivable, and its text carries the steps a person runs meanwhile; deliver reports c5 and c6 as not exercised.
- 2026-11-26, deliver (relay), branch `issue/13-presets-01-presets-02-and-presets-04-variants-seats-and-my-own-templates`: three presets scenarios (presets-01, presets-02, presets-04), the `coding` and `ownerSplit` desks, the "e2e Dev 47" seed template and their self-tests. Review round 1 CHANGES_REQUESTED (1 major, 5 minor, all fixed); review round 2 APPROVED with one minor (the presets01.c8 rewrite line, now in these Comments). Full suite at a2c087cc: `swift test` 443 + 1312 tests passed, `bun test` 459 pass, 1 skip (kh selftest, binary not built), 0 fail, `bun run typecheck` exit 0 (log `test-logs/real-e2e/13-deliver.log`). presets02.c5 and c6 stay CHECK until Issue 41.
