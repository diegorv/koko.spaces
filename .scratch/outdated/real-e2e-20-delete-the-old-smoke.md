# 20: Delete the old smoke

**What to build:** Delete `scripts/smoke.sh` and the whole `scripts/smoke/` folder: the Python checks, `kk.py`, the four Swift helpers, `cli.py` if cli-evolution Issue 10 added it, and the untracked `__pycache__/`. Then make every live document point at what replaced each check: an e2e profile or scenario, the harness itself, or `docs/manual-checks.md`. The map below is the checklist. It is D7 §3's replacement map, rewritten with the spec's scenario ids.

Before deleting `cli.py`, check whether the e2e suite already covers what it checks on the installed app (the table under "cli.py coverage"). Port only what is not covered, to one new scenario, `cli-01`.

This runs last (spec: Tickets): Issue 18's two full runs have passed, so every replacement below has run on the owner's Mac. Issue 19 has written `docs/manual-checks.md`.

**The replacement map** (from `work/design/D7-day-in-life-and-coverage.md` §3, with the spec's ids and catalogue):

| Smoke check | Replaced by | Dropped, and why |
|---|---|---|
| `setup` | Each scenario's `start` (`fresh()`, `build()`, `holds()`) and the registry of owned windows (Issues 01, 05) | The shared HOME/OTHER/EMPTY roles found by discovery, and switches used only to place windows: they caused the cascades and the "what is this testing" complaint |
| `desk_check` | The desk invariants after every step of every scenario (spec: Oracles, "Desk invariants"): nothing parked is visible, no window is off every display, Herdr and T3 Code still run, no owner window moved unless the step meant it to | The printout of the desk: the report shows the desk per checkpoint instead |
| `parking` | displays-01 (parked windows never peek onto the neighbour), displays-02 (arrangement B by displayplacer, and the first switch after the change: research 09 bug #29), and the invariant everywhere | The Python copy of `ParkingGeometry.corner` (a mirrored bug would pass); the 10 s sleeps; the four arrangements other than A and B, which the catalogue does not run |
| `race` | day-03 (alternating quickly between two apps in workspaces hidden in turn, R1 §3) and displays-01 (each display switches on its own) | The 20-run matrix of one boolean each. The 0 ms Spotify corner stays a known case in MVP 03 Issue 23 (Spotify is not used) |
| `prompts` | day-01 (⌃⌥⌘N on the AW: prompt there with the pre-fill selected, typing; the build panel on the AW; Rename… from the menu), day-02 (⌃⌥⌘N and Esc), day-04 (New Workspace from the menu), day-05 (show all keeps a minimized window; the keyboard after the last send; tidying up the call workspace) | Menu-title clicking by string for every step (the CLI does setup now) and the repeated "other display still shows X" lines |
| `zones` | day-01 (snap by hotkey and by drag on both displays, the focus border), zones-01, zones-02 | The hand-set Halves precondition (fixtures set it) |
| `inset` | Every zone checkpoint (the expected rectangle is macOS's visible frame minus the seeded `barTopInset` 54, spec: Oracles, Geometry); build-01 and day-01 (no window over the bar) | The separate script |
| `displays` | displays-01 (a click on the big screen's desktop then a switch, ⌃⌥⌘→/←, Dev and the docs to the laptop and back), day-03 (Chrome up to the AW and a send across), displays-02 (arrangement B) | iTerm as a fixture (it restored the owner's windows); the hard-coded display names |
| `unplug` (and `--lid`) | `docs/manual-checks.md` checks 1–3 (Issue 19) | Nothing: it needs a hand on the cable |
| `teardown` | The harness's restore and re-homing after every run (Issues 02, 06) | Nothing |
| `cli` (`cli.py`, cli-evolution Issue 10) | The table below: the scenarios that run each command on the installed app, plus `cli-01` for whatever they leave out | The exit-code-only case (unknown workspace, exit 3): a CLI contract check that stays in cli-evolution's own tests (spec: Scenario catalogue, switch rule) |
| `probe`, `ax`, `drag`, `pointer` (Swift) | `kh` (Issue 04) | `kk.py` and its `owned.json` model, now in `drivers/registry.ts` (Issue 05) |

The profile that stands for "the smoke passed" in a release gate or an old Issue is `full`. Where a document named one smoke check, name the scenarios in its row.

**cli.py coverage.** The cases are cli-evolution Issue 10's list (What to build, "`scripts/smoke/cli.py` … checks"). For each one, find whether a scenario in `full` runs the command on the installed app and checks the outcome with an independent oracle (an AX frame, the CG list, the events log) or a `holds()` that reads one:
1. `ping` answers and `state` is live: covered by every run (the readiness wait and the state oracle, Issue 03). Check: `rg -n '"live"|source' e2e/src/drivers/koko.ts e2e/src/oracles/state.ts`.
2. A switch to another workspace and back moves the desk. Check: `rg -n '<the driver's switch method>' e2e/scenarios e2e/scenarios/fixtures.ts`, then confirm a checkpoint follows.
3. An unknown workspace exits 3: not ported (map row `cli`).
4. `--dry-run` moves nothing. Check: `rg -n -i 'dry' e2e/scenarios e2e/src/drivers/koko.ts`.
5. A stale `--if-rev` is refused (exit 5) and the desk is unchanged. Check: `rg -n -i 'if-rev|ifRev|revision_conflict' e2e/src/drivers/koko.ts e2e/scenarios`. A retry inside the driver alone does not count: a scenario has to check the refusal left the desk as it was.
6. `new`, `rename`, `delete --yes`, `template`, `zone --window` and `send --window` each do what their reply says. Read `e2e/src/drivers/koko.ts` for the method names Issue 03 shipped. For each command, `rg -n '<method>\(' e2e/scenarios`, then confirm a checkpoint or `holds()` judges the result.

Write the result as a table in Comments: case, covered by `<scenario id> <checkpoint name>` or "not covered".

If any case except 3 is not covered, write **`cli-01`**, "An agent arranges a workspace with koko alone", at `e2e/scenarios/cli/cli-01-an-agent-arranges-a-workspace-with-koko-alone.scenario.ts`:
- story: while the owner is away, an agent uses only `koko`: it reads the state, dry-runs, acts with `--if-rev`, checks what it did, and cleans up. This is cli-evolution Release gate item 9's loop.
- Only the cases not covered elsewhere, each as a step with a `why` and a named checkpoint (`cli01.c<n> <name>`). Act only on suite-owned windows: the throwaway window (`KokoE2EWindow`) or throwaway-profile Chrome, from Issue 05. `mayMove` names no owner app.
- Its own workspace: made with `new` on the AW and deleted with `delete --yes` at the end. It never applies a template to an owner workspace or to one the day uses. A dry run is judged by the revision and the AX frames being unchanged. A stale `--if-rev` is made by moving the desk after reading the revision (a hotkey switch on that display), and judged by the refusal and the desk left as that switch left it.
- start: `fresh()` when run alone. In the catalogue it sits after presets-04 and before displays-02, so displays-02 stays last. Profiles: `full`. Minutes: 2, marked as an estimate in the spec (not yet timed by a live run).
- leaves: the desk as it found it, with the workspace it made deleted.

Adding `cli-01` also changes, in the same commit: the spec's Scenario catalogue (a row 17 for cli-01, displays-02 becoming 18, and the `full` minutes), `e2e/src/catalogue.ts`, and `e2e/src/catalogue.test.ts` (eighteen rows; `full` 2 min longer). If every case is covered, write no scenario, and the map row names the covering scenarios.

**cli-evolution Release gate item 9** (`.scratch/cli-evolution/spec.md:323`) becomes:
> 9. **E2E and skill.** `cd e2e && E2E_LIVE=1 bun run e2e --only <ids>` passes, where `<ids>` are the scenarios in real-e2e Issue 20's cli.py coverage table (`cli-01` among them when it exists). A fresh Claude Code session with the skill … *(the rest of the item unchanged)*.

Fill in `<ids>` from the table. Leave `.scratch/cli-evolution/work/release-gate.md` as it is: it records a run of the old item.

**How to rewrite each reference.** Three kinds, each rewritten its own way:
- **A dated past result** ("passed three runs out of three", "on 2026-11-21 … passed") keeps its date, result and Issue link, and drops the script name. For example, "with Issue 22 installed, `scripts/smoke.sh zones` passed three runs out of three" becomes "with Issue 22 installed, a drag check on the real Mac passed three runs out of three (daily-workflow-gaps Issue 22's Comments)". Find the Issue in the Comments that recorded the run.
- **A present-tense claim** that the smoke checks something names the scenarios from its map row, with their result in Issue 18's runs. For example, "`scripts/smoke.sh displays` covers it in A and B" becomes "e2e displays-01 checks it in arrangement A and displays-02 in B, and both passed in real-e2e Issue 18's two full runs". Where the map drops the check (for example, the six parking arrangements), say so: "the six arrangements of 2026-11-21 are not re-run".
- **An open owner check** ("the owner's check after install is `scripts/smoke.sh desk_check`, still open") names the e2e scenarios that now carry it and their Issue 18 result, or the `docs/manual-checks.md` check when it needs hands.
- Keep each evidence tag (`hand-checked`, `tested`) as it is. This Issue changes the wording, not what the spec claims was checked.

**Every reference today**, at main `a890c62`. Re-run the grep before starting: line numbers move, and cli-evolution Issues 10–15 add more after this was written (`docs/spec/cli.md` evidence, its `docs/spec/README.md` row, perhaps `skills/koko/SKILL.md`). The command is `rg -n -i 'smoke' docs scripts .scratch/*/spec.md README.md CLAUDE.md GLOSSARY.md .gitignore Tests Sources skills .agent-relay-lite`.

Living spec (`docs/spec/`, every hit rewritten, none left):
- `docs/spec/README.md:70` (the six arrangements of `parking`)
- `docs/spec/bar-bridge.md:197` (two: `parking` switches the second display by its key, and the `kk.switch` sentence about the other smoke checks. Delete the `kk.switch` sentence: it describes the deleted script)
- `docs/spec/build-mode-and-templates.md:55`, `:221` (`prompts [main|other]` → day-01's build panel on the AW)
- `docs/spec/displays.md:55`, `:63`, `:79`, `:103` (three), `:143`, `:187`, `:226`, `:242`, `:263`, `:271`, `:279`, `:280`, `:281` (two, one names `scripts/smoke/drag.swift`), `:282` (two), `:283` (unplug and lid → `docs/manual-checks.md` checks 1–2), `:286`, `:288`, `:289`, `:290`, `:320` (`unplug` detects it → manual check 1 compares `koko state` snapshots)
- `docs/spec/focus-border.md:37`, `:170`, `:172`
- `docs/spec/parking-and-rescue.md:21` (two), `:159`, `:163`, `:164`
- `docs/spec/send-and-hotkeys.md:130` (two), `:148`, `:164`, `:243`, `:247`
- `docs/spec/switching-and-show-all.md:44`, `:238`, `:243`
- `docs/spec/windows-come-and-go.md:139` (two), `:167`
- `docs/spec/workspaces.md:37`, `:183`, `:212`
- `docs/spec/zones-drag-and-snap.md:29`, `:105`, `:131`, `:133` (two), `:224`, `:225`, `:228` (one names `scripts/smoke/drag.swift`)

Feature specs (the cli-evolution spec ends with no hit; the others keep theirs as history):
- `.scratch/cli-evolution/spec.md:168` ("`scripts/smoke/kk.py` parses it" → "the e2e suite's koko driver, `e2e/src/drivers/koko.ts`, parses it"), `:273` ("`scripts/smoke.sh cli` drives the installed app." → "The e2e suite (`.scratch/real-e2e/`) drives the installed app; the scenarios in real-e2e Issue 20's cli.py coverage table check the CLI there."), `:323` (Release gate item 9, above).
- `.scratch/mvp-02-daily-polish/spec.md:23` and `.scratch/mvp-03-multi-display/spec.md:28`: finished features. Put the sentence in the past tense and add: "`scripts/smoke.sh` was deleted by real-e2e Issue 20, whose map names the e2e scenario that replaced each check."
- `.scratch/real-e2e/spec.md:5`, `:13`, `:37`, `:62`, `:63`, `:64`, `:220`, `:226`: they record the replacement. Keep them unchanged.
- Do not link this Issue's file from `docs/spec/` or from the cli-evolution spec. Its file name contains "smoke", which the acceptance grep would catch. Name it in words ("real-e2e Issue 20").

Decision records (dated history, kept):
- `docs/decisions/mvp-02-scope.md:7`, `:11`, `:14`, `:15`, `:17`, `:18`, `:19`, `:26` and `docs/decisions/mvp-03-scope.md:128`, `:130`, `:140`, `:148`. Change no record. Add one sentence after the first mention in each file (mvp-02 after `:7`'s paragraph; mvp-03 under "## Smoke checks"): `` `scripts/smoke.sh` was deleted by real-e2e Issue 20; [its map](../../.scratch/real-e2e/issues/20-delete-the-old-smoke.md) names the e2e scenario that replaced each check. `` In `mvp-02-scope.md:7`, unlink ``[`scripts/smoke.sh`](../../scripts/smoke.sh)`` to plain code, because the target is gone.

Kept, not about the script:
- `GLOSSARY.md` "Platform check" entry, `_Avoid_: smoke test, spike` (`:313` today): word guidance.

Repo files:
- `.gitignore:23-24`: delete the comment "# Python bytecode caches (the smoke scripts)" and `__pycache__/`. No tracked Python is run after this Issue. The one tracked `.py` left, `.scratch/mvp-03-multi-display/work/25/daily-draft.py`, is a dead work file and is never compiled.
- `Tests/KokoCoreTests/ParkingGeometryTests.swift:98`, `:170` and `Tests/KokoPlatformTests/Support/OwnerDisplays.swift:32`: comments that name the smoke as where an arrangement or a tolerance comes from. Reword them to name the arrangement or tolerance itself ("the six arrangements around the MacBook the owner checked on 2026-11-21", "the 2 pt a parked window may show"), with no reference to the deleted script. Comments only, no code.
- `e2e/`: comments in `e2e/native/kh/*.swift` that credit a smoke helper as the source of ported code keep the credit and add the commit it was ported from, since the file will be gone. `e2e/` is outside the acceptance grep.

Open Issues that name the smoke as a check to run (append a Comment; change no criterion, unless stated):
- `.scratch/daily-workflow-gaps/issues/20-the-open-hand-checks-of-daily-workflow-gaps.md` (criterion 1, the smoke suite): Comment "`scripts/smoke.sh` was deleted by real-e2e Issue 20. Criterion 1's checks are covered by the e2e `full` profile, passed twice in real-e2e Issue 18 (runIds …); criteria 5 and 6 are `docs/manual-checks.md` checks 4 and 10."
- `.scratch/daily-workflow-gaps/issues/21-the-open-hand-checks-of-mvp-02-and-mvp-03.md` (criteria 3–4, `smoke.sh unplug`): Comment pointing at `docs/manual-checks.md` checks 1–2. Criterion 1 is check 5.
- `.scratch/mvp-03-multi-display/issues/17-two-display-hand-check-and-spec.md`: Comment that its "smoke-checked" evidence now comes from the e2e scenarios in this Issue's map, and its hands-only checks from `docs/manual-checks.md`.
- `.scratch/mvp-03-multi-display/issues/25-smoke-checks-the-owners-day.md` (`ready-for-agent`, adds `smoke.sh daily`): set `**Status:** wontfix`, with a Comment that real-e2e's day-01 to day-05 replace it and the smoke it extends is deleted.

**Files:** scripts/smoke.sh, scripts/smoke/, .gitignore, docs/spec/README.md, docs/spec/bar-bridge.md, docs/spec/build-mode-and-templates.md, docs/spec/displays.md, docs/spec/focus-border.md, docs/spec/parking-and-rescue.md, docs/spec/send-and-hotkeys.md, docs/spec/switching-and-show-all.md, docs/spec/windows-come-and-go.md, docs/spec/workspaces.md, docs/spec/zones-drag-and-snap.md, docs/spec/cli.md, docs/decisions/mvp-02-scope.md, docs/decisions/mvp-03-scope.md, .scratch/cli-evolution/spec.md, .scratch/mvp-02-daily-polish/spec.md, .scratch/mvp-03-multi-display/spec.md, .scratch/real-e2e/spec.md, Tests/KokoCoreTests/ParkingGeometryTests.swift, Tests/KokoPlatformTests/Support/OwnerDisplays.swift, .scratch/daily-workflow-gaps/issues/20-the-open-hand-checks-of-daily-workflow-gaps.md, .scratch/daily-workflow-gaps/issues/21-the-open-hand-checks-of-mvp-02-and-mvp-03.md, .scratch/mvp-03-multi-display/issues/17-two-display-hand-check-and-spec.md, .scratch/mvp-03-multi-display/issues/25-smoke-checks-the-owners-day.md, e2e/scenarios/cli/cli-01-an-agent-arranges-a-workspace-with-koko-alone.scenario.ts, e2e/src/catalogue.ts, e2e/src/catalogue.test.ts

**File notes:** `scripts/smoke/` goes whole. The last three paths (`e2e/scenarios/cli/cli-01-an-agent-arranges-a-workspace-with-koko-alone.scenario.ts`, `e2e/src/catalogue.ts`, `e2e/src/catalogue.test.ts`) change only if `cli-01` is needed. `docs/spec/cli.md`, the CLI row of `docs/spec/README.md`, and any `skills/koko/SKILL.md` hit are cli-evolution Issue 10's additions; rewrite them by the same rules. `scripts/smoke/cli.py` may not exist if cli-evolution Issue 10 changed its plan; then the coverage table is about nothing and only Release gate item 9's text changes (to `--profile full`). Delete with `git rm -r scripts/smoke.sh scripts/smoke`, then `rm -rf scripts/smoke` for the untracked `__pycache__/`.

**Blocked by:** 18, 19

**Status:** wontfix

**Notes:**

- Spec: `.scratch/real-e2e/spec.md`, Owner decision 7 (delete once the suite covers every check worth keeping), What exists and what it becomes (the smoke rows), Scenario catalogue (ids, the switch rule: CLI contract checks stay in cli-evolution's tests), Verification model, Tickets (20 runs last). Map: `work/design/D7-day-in-life-and-coverage.md` §3. What each smoke check asserted: `work/research/04-current-smoke-harness.md` §3. Slicing: `work/review/R3-safety-quality-slicing.md` §3, its Issue 21.
- Issue 18's Comments hold the two full runIds, and each scenario's result, that the rewritten lines cite.
- Never run the live suite or any smoke check in this Issue. Nothing here touches the desktop.
- Default taken: the dated decision records (`docs/decisions/mvp-02-scope.md`, `mvp-03-scope.md`), the finished features' specs (mvp-02, mvp-03) and the real-e2e spec keep their mentions as history, with a pointer to this Issue's map. The acceptance grep allows exactly those files and the GLOSSARY word guidance.
- Default taken: `cli-01` is written only for the cases no scenario covers, and leaves out the unknown-workspace exit-3 case. The spec keeps CLI contract checks out of the e2e report. A dry run and a stale `--if-rev` are judged as desk outcomes (nothing moved), as in the skill's agent loop of Release gate item 9, not as exit codes. The spec's switch rule could also be read to exclude those two, so that is named here for the owner to overrule.
- Default taken: `mvp-03-multi-display` Issue 25 becomes `wontfix`, because it extends the smoke this Issue deletes and the real-e2e day scenarios cover its ten scenarios. The other open Issues only get a Comment.
- Risk: `cli-01`, if written, has not run live when this Issue merges, unlike the rest of the map (spec: Verification model). Its first live run is Release gate item 9's next run, or an `--only cli-01` run the owner asks for. Say this in the delivery Comment.

Test first (each fails before the change), only if `cli-01` is written:
- `catalogue.test.ts` "the catalogue lists the spec's eighteen scenarios in order with their minutes and profiles": cli-01 at 17 (2 min, `full` only), displays-02 at 18.
- `catalogue.test.ts` "full is every catalogue row in order with displays-02 last": the total grows by 2 min.
- The scenario lint (Issue 01) passes on `cli-01`: unique id matching its file, non-empty `story`, `catches` and `leaves`, every step with a `driver` and a `why`, and a fixture test of its `build()` and `holds()` on a canned `koko state`, as Issues 08–15 do for theirs.

Otherwise there is no code; no test. Checks in place of tests, each run and pasted in Comments:
- `test ! -e scripts/smoke.sh && test ! -e scripts/smoke` succeeds.
- `rg -n -i 'smoke' docs scripts .scratch/*/spec.md README.md CLAUDE.md GLOSSARY.md` prints only lines in `docs/decisions/mvp-02-scope.md`, `docs/decisions/mvp-03-scope.md`, `.scratch/mvp-02-daily-polish/spec.md`, `.scratch/mvp-03-multi-display/spec.md`, `.scratch/real-e2e/spec.md` and the GLOSSARY's `_Avoid_: smoke test, spike`. `rg -n -i 'smoke' docs/spec .scratch/cli-evolution/spec.md scripts` prints nothing.
- `rg -n 'scripts/smoke' Tests Sources .gitignore .agent-relay-lite` prints nothing.
- Every link this Issue added or changed resolves (`test -e` on each relative target).

- [ ] Test first: if `cli-01` is written, every case above fails before the change and passes after.
- [ ] The cli.py coverage table is in Comments, with each case's covering scenario and checkpoint, "not covered", or "not ported (CLI contract)".
- [ ] `scripts/smoke.sh` and `scripts/smoke/` are gone, `__pycache__/` included, and `.gitignore` has no smoke lines.
- [ ] Every reference listed above, plus any the re-run grep finds, is rewritten by the three rules, or kept as history with the pointer sentence. No evidence tag changes.
- [ ] cli-evolution Release gate item 9 names the e2e scenarios from the coverage table, and `:168` and `:273` name the e2e suite.
- [ ] The four open Issues have their Comments, and `mvp-03-multi-display` Issue 25 is `wontfix`.
- [ ] The replacement map in this Issue still matches what was done. Any row that changed is corrected here.
- [ ] The rg checks above pass, with their output in Comments.
- [ ] `cd e2e && bun test && bun run typecheck` pass, and the typecheck check (`swift build --build-tests && scripts/lint.sh`) and the full suite pass.

## Comments
- 2026-11-28: closed as wontfix by the owner, and it moved to `.scratch/outdated/` so real-e2e could be archived.
