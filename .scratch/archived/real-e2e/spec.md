# A real end-to-end suite

Archived implementation plan and owner decisions, November 2026.

**Current harness (2026-12-02).** From `e2e/`, run `bun run e2e --list` to see the 11 implemented catalogue scenarios and the two harness checks. Run `bun run e2e --profile full --list` to see all 17 catalogue rows, their planned order and time estimates. Both commands only list scenarios. [Catalogue](../../../e2e/src/catalogue.ts) · [Runner](../../../e2e/src/run.ts)

Six rows have no scenario file, namely `presets-03`, `apps-01`, `day-05`, `koko-01`, `settings-01` and `displays-02`. Profiles mark those rows `SKIP not written yet`. Naming one explicitly with `--only` or as an ID on an issue’s `E2E:` line returns a usage error (exit 2) before preflight. The legacy smoke scripts are still in the tree. [Selection rules](../../../e2e/src/selection.ts) · [Smoke runner](../../../scripts/smoke.sh)

The plan below records the intended coverage, owner decisions and dated live observations. The ticket labels record their original planning status.

On 2026-11-23 the owner asked for an end-to-end suite that drives the installed koko.spaces on their real Mac, with their real apps, through the scenarios of a normal day. The owner intended it to replace the existing smoke scripts.

**Original prerequisite.** The plan depended on Issues 01–15 of [cli-evolution](../cli-evolution/spec.md) reaching that feature’s release gate. The suite uses the socket CLI (`koko ping`, live `koko state` with a revision, and the mutation commands) for setup, waits and oracles. `Blocked by` lines below name only Issues of this feature.

Working material, all tracked: the owner's brief and decisions (`work/brief.md`), ten research notes (`work/research/01..10`), seven designs (`work/design/D1..D7`) and three reviews (`work/review/R1..R3`). This spec records the decisions and review corrections that governed the original design.

## Problem Statement

The current smoke checks (`scripts/smoke.sh`, one Python script per check) "switch between workspaces a lot without doing anything, and I can't understand what is being tested" (owner, 2026-11-23). Research 04 confirms it: `race` is twenty runs of one boolean, `prompts` and `parking` spend most of their time on switches and 130+ sleeps, results are dense lines with no stated question, and nothing backs up the owner's koko state before mutating it. They cover none of the daily-workflow-gaps features (seats, variants, accordion, app rules, closed Chrome windows, frame fidelity).

Unit tests cannot cover the rest either. KokoCoreTests are pure reducer tests, and KokoPlatformTests drive the Engine with `FakeWindowSystem` (research 08). Real AX writes, real app minimum sizes and settle times, real drags through the mouse tap, real hotkeys and two real displays have only ever been checked by hand, and the bugs found by hand (research 09: 32 of them) keep coming from exactly there.

## Solution

A Bun + TypeScript suite in `e2e/` that runs AFK on the owner's Mac (MacBook Air and AW2724HF extended, with either as main). Scenarios read like the owner's day: build the coding desk from nothing, put apps in zones, resize, close apps, open them again, rearrange, move things between displays, switch presets. Each step states the owner's reason in plain words. Each meaningful step is followed by named checkpoints that are numeric where possible and observed independently of koko's own math. The report is a narrative a person can read and a JSON file an agent can parse.

The suite:
- backs up koko's `state.json` and `settings.json`, starts koko from a fresh state with a minimal seeded `settings.json`, runs, then puts the owner's files back byte for byte, relaunches koko and sends the owner's windows back to the workspace and zone they had (re-homing);
- never quits, closes or types into Herdr (the live Claude session), never quits T3 Code;
- drives koko the way the owner does when the gesture is the point (hotkeys, title-bar drags, edge drags, ⇧-drags, build-panel and menu clicks, app launches and quits), and by `koko` CLI commands when it is only setup;
- waits on revisions, log lines and stable frames, never on bare sleeps.

## Owner decisions

The owner set the original requirements on 2026-11-23. Later decisions are dated below.

1. **Herdr is never closed or quit.** It may be moved and snapped. No key other than koko's own global hotkeys ever reaches it, and Herdr is placed by `koko zone --window` so it never holds the keyboard for a test step.
2. **Any app except Herdr and T3 Code may be quit and reopened.** An app that was running before the run is quit only after its unsaved-work check passes. When the check cannot tell (for example, an Electron app with no edited mark), the step is a CHECK (skipped and reported), never a quit. Preflight lists the owner apps whose quit steps will be skipped unless the owner quits them first. Every owner app the suite quit is relaunched at the end.
3. **"Presets" means both** variants with seats (⌃⌥⌘L, the build panel, `koko variant`) and the owner's own templates (Save as template…, apply, rename, overwrite).
4. **Backup and restore**, not a separate profile. A crash leaves a pending backup that `bun run e2e:restore` puts back; preflight refuses to start while one is pending.
5. **AFK.** The owner is away; about 30–60 minutes; hands-only checks are outside the suite (decision 17).
6. **Bun + TypeScript**, patterned on the owner's earlier suite (`/Users/diegorv/dev/workspace-ai/aeroespace-spaces/test/e2e`, research 05). Native input and AX go through one small Swift helper, `kh`.
7. **`scripts/smoke.sh` and `scripts/smoke/*` are deleted** once the suite covers every check worth keeping.
8. **The suite depends on the cli-evolution CLI.** The owner asked cli-evolution Issue 03 to add `windows[].windowID` and `windows[].pid` to `koko state` (commits 88cc4b0, 1876fde), so koko windows join macOS windows by id, not by title.
9. **displayplacer may flip the arrangement AFK, with guards** (displays-02): only with exactly the two known displays in arrangement A, the exact `displayplacer list` line saved in the restore file first, restored in a `finally` and by `e2e:restore`; if A does not come back, the suite stops and the report opens with a banner.
10. **The harness may set and undo the macOS settings the drags need** (native tiling off, "Click wallpaper to reveal desktop" = Only in Stage Manager): it records the original values in the restore file first and puts them back at the end and in `e2e:restore`.
11. **Fresh start seeds a minimal `settings.json`**: the owner's `barTopInset` (54) and focus border colour, plus the accordion templates that `--only` rebuilds need (the CLI cannot mark accordion zones). Accordion marks that are the subject of a scenario are made with the real build panel.
12. **The owner's own Chrome is a test app** (owner, 2026-11-25, replacing the throwaway profile; Issue 27). The owner does not quit Chrome before a run, and preflight does not refuse a running Chrome. The suite uses the owner's Google Chrome and profile in the test workspaces: it moves the owner's Chrome windows there, opens its own windows in the owner's profile and closes only those, and may quit and reopen Chrome in reopen tests. The teardown relaunches Chrome when it ran at the start, and re-homes the owner's Chrome windows.
13. **Re-homing after the run.** Before the backup the suite records where every owner window was (workspace, zone or free frame, display). After the restore it sends each one back with `koko send --window` and `koko zone --window`, joined by `windowID` or, for an app the suite relaunched, by bundle id and title. What it cannot match is listed in the report.
14. **The owner's Dev accordion is ↕.** ↕ is the daily path; ↔ appears once, as the case where GitHub Desktop (960 pt minimum) does not fit (930 pt).
15. **Behaviour that works as built but may not be what the owner wants** is asserted as built, in a separate report section "Works as built, maybe not as you expect", each line citing the spec. Two are known. A Dock click selects the physical display containing the clicked item's center, since every mouse-down sets the focused display (`WorkspaceState+Pointer.swift`). The day-02 check measures the clicked tile on either screen and expects Dev there with the peer unchanged. Un-minimizing or unhiding switches the focused display (`followComebacks`). The owner decides later whether either becomes a koko Issue.
16. **Sign-off.** A koko Issue that touches the desk names the scenarios it must pass on an `E2E:` line (for example `E2E: quick, day-02`). After its merge it stays `ready-for-human` until the owner's AFK run posts the report path in its Comments.
17. **Hands-only checks live in `docs/manual-checks.md`**: unplug and replug, lid close, the physical fn key, the Settings colour well, the Accessibility grant, a reboot, a real ⌘Tab.
18. **The harness's own tests run for every Issue**: `cd e2e && bun test && bun run typecheck` joins `checks.suite` in `.agent-relay-lite/config.json` (Issue 01 adds it).

Decisions the implementer takes, stated so nobody re-asks:
- Typed text goes to koko's prompts as pid-posted text or an AX value, and buttons are pressed through AX. Return and Esc are never posted through the HID tap.
- A small suite-owned app, `KokoE2EWindow` (a 1×1-minimum AppKit window whose title the suite sets), is used only where a scenario checks a code path that must not depend on where macOS opens a real app's window, and as the key sink of the hotkeys-armed canary (a Chrome sink would leave a Chrome process that can take a Chrome seat). Story steps use real apps. TextEdit and Calculator are not used (owner request, 2026-11-22, research 09).
- Synthesized ⌘Tab does not reach the app switcher (cli-evolution spec, Problem Statement). The suite activates the app with `NSRunningApplication.activate` and the report says "activated Chrome (⌘Tab stand-in)". A real ⌘Tab is a manual check.
- On owner input mid-run (HID idle time shorter than the suite's own last input, read on two consecutive polls, the second newer than the first; Issue 26), on SIGINT or on SIGTERM: stop all input, release modifiers and the mouse button, restore the files and the macOS settings, relaunch koko, re-home, and quit the apps the suite launched (Apple Event, or `kill -TERM` for `quitVia: term`, with no input), naming any that still run in Leftovers.
- Reports live in `~/Library/Application Support/koko-spaces-e2e/runs/<runId>/`, with `e2e/out/latest` as a symlink, so removing a worktree never loses one.
- The catalogue estimates 10 min for `quick`, 32.5 min for `day` and 63.5 min for `full`. Each total includes 1.5 min for preflight and backup, 1.5 min for restore, and the estimates for any unwritten rows in the profile.

### Catalogue display roles

The built-in MacBook and external AW2724HF keep separate physical roles through daily catalogue runs. The owner selected AW-main support on 2026-11-26. Preflight joins the two macOS screens to Koko by UUID, corroborates the main flag and physical frames, and records their roles in the report. The suite accepts an extended desktop in either order, including the owner's AW at (0, 0) and the MacBook to its left at (-1470, 711). It preserves the actual arrangement. Missing or conflicting readings refuse the run. Decision 9's extra guards for the separate displays-02 flip still apply.

The main screen receives workspace 1 on first launch. The other receives workspace 2. The story renames the laptop's initial workspace Ai and leaves the initial AW workspace as its spare. With AW main, Ai is workspace 2 and the spare is workspace 1. With MacBook main, Ai is workspace 1 and the spare is workspace 2. Dev, Web, Call and Notes are created in their normal order. Physical frame checks use the screen's measured coordinates, menu labels list the main screen first, and workspace hotkeys use the target workspace's number. In day-02 the Dock click shows Dev on the screen containing the tile. Back on that same screen restores the prior desk before Dev returns to the AW.

The 2026-11-26 AW-main run confirmed that the laptop received workspace 2. Of the 11 implemented catalogue scenarios it selected, one finished CHECK and ten failed. Day-01 stopped while focusing VS Code, and the following nine scenarios failed while setting up their starting desk. [AW-main run report](work/live-aw-main-20261126/report.md)

## Original migration plan

| Piece | At design time | Planned change |
|---|---|---|
| `scripts/smoke.sh`, `scripts/smoke/*.py` | One Python script per check, no backup, sleeps | Deleted (Issue 20). D7 §3 is the replacement map |
| `scripts/smoke/{probe,ax,drag,pointer}.swift` | Four separate helpers | Ported into `e2e/native/kh/` (Issue 04), then deleted |
| Manual checks | Spread over Issue Comments and the smoke's `unplug` | `docs/manual-checks.md` (Issue 19) |
| `.agent-relay-lite/config.json` `checks.suite` | `swift test` | `swift test && cd e2e && bun test && bun run typecheck` (Issue 01) |
| koko Issues' manual-check boxes | Hand checks, ticked by a person | An `E2E:` line naming scenarios; `ready-for-human` until the run posts its report (Issue 17 documents it in `docs/agents/issue-tracker.md`) |
| `koko state` | Live read model with `windowID` and `pid` (cli-evolution 03) | Join each Koko window to its macOS window by ID |

## Architecture

The layout, module list and package scripts are in `work/design/D1-harness.md` §1. Summary:

```
e2e/
  package.json  bunfig.toml  tsconfig.json
  native/kh/*.swift            the Swift helper (keys, mouse, windows, guard, session)
  native/KokoE2EWindow/*.swift the throwaway window app
  src/run.ts  src/restore-cli.ts
  src/core/{proc,guard,clock,poll}.ts
  src/drivers/{koko,kh,apps,app-catalog,desktop,registry}.ts
  src/oracles/{state,join,frames,events,desk}.ts
  src/safety/{backup,restore,preflight,owner,signals,rehome}.ts
  src/dsl/scenario.ts  src/report/{model,markdown,json}.ts
  scenarios/<family>/<id>-<slug>.scenario.ts
```

`bun run e2e` is a plain script, never `bun test`, so the self-tests can never drive the desk. `scenarios/` is outside bun's test root. `kh` is built with `swiftc` by `bun run e2e:build` and is outside `Package.swift` and `scripts/lint.sh`.

### Drivers: who does what

| Action | Driver | Why |
|---|---|---|
| Fixtures, waits, state reads | `koko` CLI (`drivers/koko.ts`) | Deterministic, answers after the state write, carries the revision |
| Hotkeys (⌃⌥⌘ digits to switch, ⌃⌥⌘⇧ digits to send, ⌃⌥⌘F1–F9 by key code, ⌃⌥⌘L/C/B/M/N/0, ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← to move between displays) | `kh keys` (CGEvent, posted at the HID tap) | koko registers Carbon hotkeys (`RegisterEventHotKey`); synthesized events reach them (research 04, R2). Key codes avoid the MacBook's media-key fn layer |
| Title-bar drags, edge drags, ⇧-drags, desktop clicks | `kh mouse` | Paced events through koko's mouse tap. ⇧ is a real shift key-down event held through the drag (koko reads the system modifier state, R2), not a flag on the mouse events |
| Window frames, focus, close button, grab points | `kh windows` (AX + CG list) | Independent of koko |
| Build panel, menu rows, alerts, name prompt buttons | `agent-desktop` headless (`click @ref`, `snapshot`), or `kh` AX press | No cursor movement, no keyboard focus needed (research 06). Never `--headed` |
| Screenshots for the report | `agent-desktop screenshot` | Already has Screen Recording |
| Launch, new window, quit, activate apps | `drivers/apps.ts` + `app-catalog.ts` | Per-app recipes from research 07 and D6's tail |

The CLI wrapper branches on the reply's error `code`, never on the exit code alone: exit 4 holds `refused`, which scenarios expect, as well as `not_trusted`, which aborts (R2). Display-scoped commands always pass `--display`.

### Oracles

- **State.** The harness reads schema 11 from `koko state`. It reads each display’s shown workspace, the focused display, window keys, IDs, PIDs and placements, zone numbers, accordion direction, seats, active variants and waiting places. [State oracle](../../../e2e/src/oracles/state.ts)
- **Geometry, independent of koko:** a zone's expected rectangle is computed from macOS's visible frame of the display as `kh displays` reads it, minus the `barTopInset` the suite itself seeded, times the zone fractions of the template or the drag plan. It is never computed from koko's own `visibleFrame`, which would let koko's math check itself and miss the bar-inset class of bug (R3 §2.1). koko's `visibleFrame` already has the inset removed (`LiveDisplayProvider.swift:19-22`, live y = 87 on the MacBook = 33 + 54, R2), so a mismatch between the two is itself a failing checkpoint.
- **Frames:** AX frames read by `kh` and joined to koko windows by `windowID`. Tolerance ±2 pt for native apps, ±4 pt for Electron apps after a stable-frame wait. A parked window is checked as "at most the one-point sliver inside any display's visible frame" (overlap ≤ 2 pt; `ParkingGeometry` keeps that sliver on purpose), never by its exact y (macOS lifts parks 27–51 pt).
- **What koko did:** the events log (`log stream --level info`, subsystem `dev.diegorv.koko-spaces`, category `events`), captured for the whole run and sliced per step. Every "nothing changed" checkpoint names the log line that proves koko handled the input (a positive control), so a lost key never passes as "nothing moved" (R3 §2.2).
- **HUD text:** read through AX from the KokoSpaces process (hand checks of daily-workflow-gaps 15–17 did this). The log line `announce on <screen>` says which screen. If Issue 07's probe shows AX cannot read it, the checkpoint becomes a screenshot plus the log line, and the report says so.
- **Menu rows** read `"<name> · <n> windows"` (R2), not `"<number> · <name>"`.
- **Desk invariants after every step:** nothing parked is visible on any display, no window is off every display, Herdr and T3 Code are still running, no owner window moved unless the step meant it to.

### Settle

`core/poll.ts` is the only wait: `until(predicate, cap)` and `stable(read, window, cap)`. A step waits for the revision to move (or a named log line), then for the frames it checks to hold still. A self-test fails on any `sleep` outside `poll.ts`. Assertions are never retried; a cap that runs out is reported as such.

### Safety

The full design is `work/design/D1-harness.md` §4. With the review corrections (R3 §1):

- **Backup** records the owner’s window baseline before quitting Koko. After Koko quits, the harness backs up its regular files (including state.json, settings.json and snapshot.json when present) and exports its defaults to `~/Library/Application Support/koko-spaces-e2e/pending/backup/`. It verifies SHA-256 digests before starting fresh. Defaults capture requires a clean process result (exit zero, no signal or timeout) and a readable regular export file. Failed capture blocks fresh-state removal, seeding and scenarios. Generic nonzero status or missing-domain stderr is uncertainty, not proof of absence; absence is unsupported until discriminating evidence is verified. The restore file is rewritten atomically before each entry is used.
- **Restore** verifies each declared file, defaults plist and extra against the backup manifest and prepares checked copies under `pending/`. It then quits koko, preserves the current domain, and moves the current files aside. Before installing each prepared file it checks that koko is still quit and the bytes match. It verifies the installed files and imports the verified prepared plist. An essential failure keeps `pending/` and the displaced evidence, skips koko's relaunch and window re-homing, and reports the independent cleanup steps. A missing manifest for a recorded completed backup is an essential failure (audit-hardening Issue 04). `e2e:restore` refuses when the installed koko build differs from the one the backup recorded, or when the owner's files changed after the backup, unless told otherwise; `--dry-run` prints the plan. Before importing defaults, the current domain must be preserved successfully. Unknown or failed preservation leaves recovery pending without importing or deleting defaults. Legacy absent-domain records lack verified absence evidence and cannot authorize deletion; recovery refuses them for manual inspection (audit-hardening Issue 01).
- **Baselines** are taken before koko is quit for the fresh start (afterwards every window has been unparked and the baseline would be wrong).
- **Herdr guard, three layers:** `kh keys` refuses at post time when the focused AX element belongs to Herdr or T3 Code (global koko hotkeys are allowed: koko consumes them); `core/guard.ts` refuses any spawned argv that could quit, close or kill a protected app; a canary check after each koko relaunch proves the hotkeys are registered again before any ⌃⌥⌘ key is posted, so an unregistered hotkey never falls through to the front app.
- **Typing:** only into koko's own prompts, after `kh` confirms the focused AX element is the prompt's text field.
- **Owner input:** watched all run; see the abort rule above. One stray HID event about once a minute that nobody made must not stop a run, so a single reading does not abort; the accepted cost is that one quick click may not stop the run, while a hand on the Mac (a stream of events) does. The screen lock is checked before every posted event, not only at preflight. Owner activity, signals and fatal driver refusals latch the first abort reason. After that, every new experimental mutation is refused at its external boundary, including retries and actions in the current step or probe. An operation already running can finish. Reads, input release, cleanup of the resources the probe acquired and the session's authorized replay remain available. A concurrent experimental action does not inherit cleanup permission.
- **Run lock:** one run at a time (`pending/lock`); the live suite refuses to start without `E2E_LIVE=1`, so a relay build can never run it.
- **Display arrangement and macOS settings** are entries in the restore file (decisions 9 and 10).

### Recovery completion and retry

The owner approved this target contract on 2026-11-26 in audit-hardening Issue 05. Issue 06 implements overall reporting and exit behavior. It can ship before Issue 07, which implements durable completion and retry. Issue 05 records the decision only.

| Work owed by the run | Essential outcome |
|---|---|
| Koko files and defaults | Verify restored files, including recorded absences, and record defaults restoration separately. Keep Issue 01’s refusal when defaults absence is unverified and Issue 04’s payload validation and dependent-step gates. |
| Display arrangement and macOS settings | Restore the saved arrangement if the run changed it. Restore each setting the run modified to its recorded prior value or verified absence. |
| Koko and owner apps | When Koko was running beforehand, it must be ready again. Each owner app the suite shut down must be available again. An app whose recovery cannot be verified remains pending. |
| Owner windows | Re-home the recorded owner windows. List every unmatched or unresolved target and keep that stage pending. |
| Input release | Release any keys, modifiers and mouse buttons held by the suite. The original abort stays latched throughout release and recovery. |

Only cleanup of suite-created apps and windows, caffeinate and temporary files is optional. Keep those leftovers visible as warnings, including after retirement. Input release and scoped recovery retain their existing authorization. A suspended experiment stays blocked after abort. Standalone restore uses no experimental input.

**Run verdict and exit.** Keep the scenario verdicts and counts in both Markdown and JSON. Report recovery outcomes by stage, including failures, skips, pending work, warnings and the next safe action. A thrown recovery error leaves its essential obligation unresolved. Apply the first applicable row:

| Condition | Overall result |
|---|---|
| Run aborted | ABORTED with its first reason. SIGINT exits 130, SIGTERM exits 143, owner-input abort exits 1. Report any recovery failure alongside it. |
| Scenario verdict is FAIL or essential recovery failed or remains unresolved | FAIL, exit 1. Keep failed or unresolved essential recovery pending. |
| Essential recovery finished, but retiring the pending record failed | CHECK, exit 1. Record retirement as the remaining action. |
| Otherwise, including optional leftovers alone | Keep the baseline scenario verdict and exit, including PASS/0 and CHECK/1. |

The standalone restore CLI exits 1 when an executed step fails, including optional cleanup, when essential work requires manual recovery, or when retirement fails. Optional leftovers alone do not retain `pending/` after essential work is resolved. A successful retirement-only retry exits 0. Existing usage and preflight refusals exit 2. A later recovery attempt records its own outcome alongside the original run history.

**Retry and retirement.** For each essential stage, bind evidence to its run and target. Mark it complete durably only after verifying the required outcome. A marker written on entry proves that work may have started. Track files and defaults separately even when the same executor restores both. Skip completed work on every retry. Check drift only for unfinished work eligible to run. Retry a stage automatically when the record establishes it never started or its failure had no effect, and current evidence confirms it is safe.

If an interruption, a missing completion record, a partially applied stage or a legacy record leaves the effects uncertain, preserve the backup, displaced originals and pending record. Identify the run, affected stage and targets, available evidence and manual action. An uncertain defaults import or partially completed window re-homing requires this refusal when safe replay cannot be established. A generic override, including `--yes`, never authorizes repeating a completed or ambiguous mutation. Automatic progress tracking for each individual window and inference of legacy write history are outside Issue 07.

The owner may explicitly resolve a specific stage of a specific run by **confirming a manual repair** or **accepting its current state**. Record which choice they made and their reason or evidence. This input-free record resolves only the named obligation and preserves the original run verdict. Each dependent stage still needs its own safety prerequisites or separate manual resolution. Accepting a closed app leaves its unmatched windows pending. Retire only after every applicable essential stage has verified completion or an explicit manual resolution. A failed retirement is retried on its own. Leave completed files, defaults, displays, settings, apps and windows untouched.

After a crash, standalone recovery checks the saved display arrangement, system settings, owner-app readiness and window placements against current observations. An unexplained difference stays pending for a named resolution. Koko's recorded process ID and start time identify the suite instance that recovery may quit, and a verified suite quit permits reopening a previously running Koko. A partial input-release receipt keeps release pending for manual resolution.

Run `bun run e2e:restore --dry-run` to inspect the numbered stages. To document a correction, use `bun run e2e:restore --resolve RUN STAGE repair "what I checked"`. To keep the current state, use `accept` in place of `repair`. The command records one decision in the pending run, prints the remaining obligations and retires the record when all essential work is settled. Inspect the history and optional leftovers in `done/<run>/restore.json` after retirement. The original Markdown and JSON run reports keep the verdict of the original attempt.

| Worked outcome | What the owner sees |
|---|---|
| All scenarios pass, but an owner window cannot be matched | Scenario counts still show all passed. The run reports FAIL/1, names the window and keeps re-homing pending. |
| All scenarios pass, all essential stages finish, and moving `pending/` to `done/` fails | The run reports CHECK/1. Retry only the directory retirement, even if the owner has edited settings since. A pre-existing FAIL or ABORTED retains its precedence. |
| Recovery stopped during defaults import and the owner edited defaults afterward | The completion record cannot establish what the import changed. Refuse another import, preserve evidence and keep the stage pending. The owner can repair it or accept the current domain, recording that choice and its reason for this run and stage. |

### Scenario DSL and report

The DSL shape and an example are in D1 §5. Rules: a scenario declares `story`, `catches`, `start` (a `holds()` check of the desk it expects, and a `build()` that makes it by CLI when run alone), `steps` each with an owner-worded `why`, named checkpoints (`day01.c4 chrome-seated-right-half`), `never`, and what it leaves. A scenario carries the desk of the one before it only after `holds()` passes; otherwise it rebuilds.

The report (D1 §6) opens with the summary table, then per scenario: the story, each step with its reason, each checkpoint ✔/✘ with expected and actual in plain words and what saw it, screenshots at checkpoints, then the "Works as built" section, the leftovers diff (owner windows not re-homed, apps not relaunched, settings not restored) and the probe facts the run relied on. Statuses: PASS, FAIL, CHECK (could not be judged, with the reason), SKIP (a precondition the owner controls, such as an owner app that could not be quit), INFO.

## Scenario catalogue

R1 §2 consolidated 56 design scenarios into the following 17 rows. The first-launch workspace numbers follow the main display. Ai is the MacBook’s workspace (2 when the AW is main, 1 when the MacBook is main). Dev is created on the AW, followed by Web, Call and Notes as the story progresses. [Display preflight](../../../e2e/src/safety/preflight.ts)

The minutes column gives the estimates printed by the runner, including estimates for unwritten rows. The measured November 26 durations follow the table.

| Order | Id | Title | Sources | Est. min | Profiles |
|---|---|---|---|---|---|
| 1 | build-01 | koko starts with nothing: two screens, nothing moves | D2-01, D4-01 C1 | 1 | quick, day, full |
| 2 | day-01 | Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50 | R1 §2b day-01; D7 S-day-01; D2-02; D3-01, D3-04 s5, D3-05; D5-01 seats; D2-05 menu rename | 6.5 (quick cut 4.5) | quick (to "Chrome joins"), day, full |
| 3 | day-02 | A focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen | D7 S-day-02; D5-03 (no trap), D5-05; D3-07; D6-01; D4-07; D2-05 (⌃⌥⌘N + Esc) | 5.5 | day, full |
| 4 | zones-01 | Fiddling with the split: give Chrome 60 %, overshoot to the edge, resize from the outer edge, ⇧-resize | D3-02, D3-03 | 3 | full |
| 5 | day-03 | A call: WhatsApp and the shared Chrome page on the big screen, then everything goes home | D7 S-day-03; D4-04; D4-05 s1–3 | 5 | day, full |
| 6 | day-04 | Notes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template | R1 §2b day-04; D7 S-day-04; D3-08; D2-06 | 5 | day, full |
| 7 | zones-02 | Rearranging by hand on the laptop: swap sides, a third window arrives, stack it, float it, drop it on the menu bar | D3-06, D2-04 | 3 | full |
| 8 | presets-01 | The coding desk gets a review layout that pulls Chrome in, then goes back | D5-01 (⇧-drop, re-seat), D5-02 (fixed per R2), D5-04 | 3.5 | full |
| 9 | presets-02 | My own templates: save the code split, use it on the laptop, rename, overwrite | D5-07, D5-08 | 2.5 | full |
| 10 | presets-03 | VS Code always opens in Dev on the big screen; a rule beats an old seat | D4-03, D2-07 control, D5-10, D6-04 s3, D6-12 c5 | 3 | full |
| 11 | apps-01 | Apps quit and come back at awkward moments: evening quit, morning reopen, a reopen on the other screen, an app replacing another in its zone | D6-03, D6-08, D6-04 s2, D6-05, D6-06 (GitHub Desktop only); R1 §3.3 | 3.5 | full |
| 12 | displays-01 | Two screens all day: each switches on its own, a click on the big screen's desktop, Dev and the docs go down to the laptop and back | D4-02, D4-06, D2-03, D3-09, D4-09 s1–3, D4-08 s2–3, D3-10 | 5 | full |
| 13 | day-05 | Evening: find everything, minimize and hide, tidy up the call workspace, quit the day's apps and koko | D7 S-day-05 s1–5; D6-07, D6-09, D6-12 s1 | 4 | day, full |
| 14 | koko-01 | Next morning and a crash: the desk comes back, seats still catch apps | D7 S-day-05 s6–8; D5-11; D6-10, D6-11 | 2.5 | quick (quit + relaunch only), day, full |
| 15 | settings-01 | Restore defaults keeps my bar inset and border colour; a koko hotkey never types into an app; a hotkey another app holds is reported | D7 §2 "S-set"; research 09 #16 | 2 | full |
| 16 | presets-04 | Planning in thirds: Halves → Thirds remap; a variant made before any window spreads them | D2-06, D5-09 | 2.5 | full (corners) |
| 17 | displays-02 | The main display flipped and back: the first switch after it still works; displays sleep and wake at lunch | D4-10; R1 §3.5 | 3 | full (guarded, decision 9) |

Issue 09 recorded the elapsed times for rows 1–2 on 2026-11-26 in runs `20261126-020723-065d4d4` and `20261126-021015-065d4d4` (build-01 13.8 s and 13.4 s, day-01 84.2 s and 84.4 s), and `--profile quick` run `20261126-021306-065d4d4` (day-01 to its quick cut 71.6 s). The archived table rounded those measurements to 0.25 and 1.4 min (1.2 min to the quick cut). [Issue 09 run record](issues/09-live-run-2-the-morning-desk-twice.md)

Owner variations R1 §3 added, and where they go: a link opening in a Chrome window parked in another workspace (day-02); two Chrome windows in two workspaces on one screen, flipped with ⌘` (day-02); an app replacing another in its zone, then the first returns (apps-01); alternating quickly between two apps in workspaces that are hidden in turn (day-03); displays sleeping and waking (displays-02); the owner's real ~52/48 split where GitHub Desktop just fits (presets-01). A Chrome tab torn out into a window waits until the probe run shows the drag driver is safe on Chrome's tab strip. Spotify is not in the owner's app list and is not used.

Each behaviour has one home (R1 §2b): "doesn't fit its zone" → displays-01 (plus the ↔ case in day-01); workspace move ⌃⌥⌘⇧→ / ⌃⌥⌘⇧← → displays-01; app rule and preferred display → presets-03; koko quit and relaunch → koko-01; show all → day-05; a seat catching a reopened window → day-01 (Chrome), day-02 (Claude), day-04 (Todoist).

**Switch rule.** Every switch states its reason in the owner's words and is followed by a checkpoint on what came back where. A round trip goes to a workspace with something on it (Chat, Web, Dev), never to an empty workspace made for the test (R1 §0.3). CLI contract checks (exit codes, dry runs, refusals for typos) stay in cli-evolution's own tests and are not in this report.

### Corrections the scenarios must carry (R2)

- First launch: Workspace 1 (Halves) on the main display and a new workspace (Halves) on every other display; existing windows become free members and nothing moves except windows that sit over the bar.
- A new window of a seated app that opens in the shown workspace always takes its seat (`seatNewcomer` has no "already has a window" check). The "first window only" rule applies only to a window that opens on the other display (daily-workflow-gaps Issue 18). D6 AC02.c2 and AC06.c3 are wrong; D3 and D7 are right.
- D4: Chrome on the AW does not join a new Web workspace by itself; it needs `koko send <ws> --window`. The status label "1 Brain | 2 Code" is 16 characters and shows "1 | 2"; names stay short so the 12-character rule is exercised on both sides on purpose (D7). A half-way drag above the MacBook's bar ends with the window's top at y 87 after the next scan.
- Relaunch resets every workspace to its first variant.
- The remaining per-claim verdicts are in `work/review/R2-correctness.md` §1–4; a scenario Issue reads the rows for its sources.

### Probe run

Issue 07 answers on the owner's Mac what the designs could not check (R1 §4b, R2 §6, R3 Issue 06): Carbon hotkeys from flags-only events; HID idle time under synthetic input (no false owner-input aborts); unsaved-work marks per app; the build panel's AX tree (tiles, ↕/↔ segments, variant buttons, tile context menus, prompts, alerts); HUD text by AX; the status item on each display; grab points per app (Herdr, GitHub Desktop, VS Code, Chrome's tab strip, kitty decorations, Claude, KokoBrain, WhatsApp); `open -a` vs a Dock click; minimum widths of Todoist, ChatGPT, Chrome, WhatsApp and Herdr; where each app reopens; whether a new window in the owner's Chrome arrives within 10 s and AppleScript sees it (decision 12); `koko state` latency after an app launch; pid-posted text reaching koko's prompt; drag pacing and drop accuracy near the divider magnet; screensaver and lock under `caffeinate`. P14 treats a neighbour in front as an ordinary measurement refusal. Owner input, a locked screen or unarmed hotkeys interrupt both its divider trials and its final Shift-drag experiment and stop the remaining probes. The answers go into `e2e/probed.md` and `app-catalog.ts`, and scenario Issues read them.

## Verification model

A relay-lite build is AFK in a worktree. It can run `cd e2e && bun test && bun run typecheck`, `bun run e2e:build`, `kh selftest` and `bun run e2e --list`, and nothing that drives the desk (`E2E_LIVE` is never set there). So:

- Every ready-for-agent Issue is verified by self-tests with fakes, the scenario lint, fixture tests of each `build()`/`holds()`, and `--list`. These Issues carry no manual-check boxes.
- Live behaviour is verified in `ready-for-human` **live-run Issues** (07, 09, 18): the owner installs main and leaves the Mac, and the Herdr session runs the named profile and pastes the report path into the Issue's Comments. Each failure becomes a `needs-triage` Issue, classified as a koko bug, a harness bug or drift.
- Scenario Issues of a wave are blocked by the live run of the wave before, so no family is written blind against facts nobody has observed (the owner's earlier suite: 97 failures, 7 harness bugs and 9 drifts from families written ahead of a live run, research 05).

## Out of Scope

- Hands-only checks (decision 17): unplug and replug, lid close and open, the physical fn key, the Settings colour well, the Accessibility grant and revocation, a reboot, a real ⌘Tab, and macOS tiling toggled by a person.
- Native fullscreen (off by default behind a flag; flaky Spaces animation).
- The original plan excluded the zone layout editor, missing apps, the closed-app policy and fingerprint re-match. Koko now retains waiting places for eligible members of an app that quits. [Window lifecycle](../../../docs/spec/windows-come-and-go.md#an-app-that-quits-leaves-a-waiting-place)
- A self-resizing test app for daily-workflow-gaps Issue 16; it stays a manual check.
- Running the live suite in CI or a VM.
- Changing koko's behaviour. A scenario that finds a bug files a `needs-triage` Issue; it never loosens a checkpoint.

## Tickets

The original sequence and labels are recorded below. The [archived issues](issues/) hold the implementation records. Issues 14–16, 18 and 20 are filed under [outdated work](../../outdated/).

| # | Issue | Blocked by | Status |
|---|---|---|---|
| 01 | The e2e harness runs an empty scenario and writes its report | none | ready-for-agent |
| 02 | Backup, restore and preflight protect the owner's state | 01 | ready-for-agent |
| 03 | The koko driver and the independent oracles | 01 | ready-for-agent |
| 04 | kh, the Swift hands | 01 | ready-for-agent |
| 05 | Apps, the throwaway window, the throwaway Chrome profile and agent-desktop | 03, 04 | ready-for-agent |
| 06 | The owner's windows go back where they were after a run | 02, 03, 05 | ready-for-agent |
| 07 | Live run 1: the probe run on the owner's Mac | 02, 05, 06 | ready-for-human |
| 08 | build-01 and day-01: from nothing to the morning desk | 07 | ready-for-agent |
| 09 | Live run 2: the morning desk, twice | 08 | ready-for-human |
| 10 | day-02 and zones-01: a focus hour, a second Chrome, and fiddling with the split | 09 | ready-for-agent |
| 11 | day-03 and displays-01: a call, and two screens all day | 09 | ready-for-agent |
| 12 | day-04 and zones-02: notes on the laptop, and rearranging by hand | 09 | ready-for-agent |
| 13 | presets-01, presets-02 and presets-04: variants, seats and my own templates | 09 | ready-for-agent |
| 14 | presets-03 and apps-01: rules, and apps that quit and come back | 09 | ready-for-agent |
| 15 | day-05, koko-01 and settings-01: the evening, the next morning, a crash, and settings | 09 | ready-for-agent |
| 16 | displays-02: a display change and the first switch after it | 11 | ready-for-agent |
| 17 | Run profiles, `--issue` and the `E2E:` line | 08 | ready-for-agent |
| 18 | Live run 3: the full suite | 10, 11, 12, 13, 14, 15, 16, 17 | ready-for-human |
| 19 | docs/manual-checks.md holds the checks that need hands | none | ready-for-agent |
| 20 | Delete the old smoke | 18, 19 | ready-for-agent |

- 02, 03 and 04 each need only 01 and can run in any order. 02 and 04 are the largest; each Issue says where to split it if the build runs long.
- 07 is the first time the harness touches the desk. Nothing that writes a scenario starts before it.
- 10–15 each need only 09 and can run in any order; they add scenario files in different folders and share only `e2e/scenarios/fixtures.ts`, which 08 creates.
- 19 can run at any time.
- 20 runs last: it deletes the smoke only after the full suite has passed twice (18).

The original plan called for `/relay-lite:ledger real-e2e` to create the ledger. Each Issue cited the design and spec sections its implementation needed.
