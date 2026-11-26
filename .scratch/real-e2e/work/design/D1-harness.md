# D1: the harness of the real e2e suite

Design only. Binding inputs: `../brief.md` (owner decisions 1-8), research 04, 05, 06, 07, 10, and `.scratch/cli-evolution/spec.md` (Contract). Nothing here was run. Facts marked "unverified" have to be confirmed on the first real run before anything is built on them (lesson of aerospace triage 11-18: a gate built on an attribute nobody probed turned into 26 false CHECKs).

Shape in one line: Bun + TypeScript orchestrates; one Swift binary `kh` ("koko hands") does every physical input and every AX/CG window read; the `koko` CLI builds fixtures and serves as the main state oracle; `agent-desktop` handles koko's own UI (status menu, build panel) without physical input and takes screenshots; a restore file records every change before it happens, and one command replays it.

## 1. Location and layout

`e2e/` at the repo root, a self-contained Bun project. SwiftPM builds only the targets that `Package.swift` declares, and `scripts/lint.sh` lints only `Package.swift Sources Tests`. So nothing under `e2e/` enters `swift build`, `swift test`, the format lint or the SW-5 AX fence (the fence greps `Sources Tests`, and `kh` legitimately uses `AXUIElement`). No change to `Package.swift` or `lint.sh`.

```
e2e/
  package.json          scripts below; devDependencies @types/bun, typescript only
  bunfig.toml           [test] root = "src"   (scenarios/ is never collected by bun test)
  tsconfig.json         strict, noUncheckedIndexedAccess, verbatimModuleSyntax (aerospace's settings)
  native/kh/            one Swift binary, several files, no package
    main.swift          subcommand dispatch, JSON out, exit codes
    Keys.swift          combo parser, ANSI key-code table (digits by position, F1-F9 codes), post
    Mouse.swift         drag and click with pacing and held modifiers
    Windows.swift       CG list, AX frame get/set by CG id, focus, close, grab-point discovery
    Guard.swift         protected bundles, focus verification at post time (pure parts testable)
    Session.swift       lock, display sleep, HID idle, TCC preflights, WindowManager prefs
  src/
    run.ts              `bun run e2e`: args, preflight, session, scenarios, teardown, report
    restore-cli.ts      `bun run e2e:restore [--dry-run]`
    core/proc.ts        the ONLY place that spawns a process (Run type with timeout)
    core/guard.ts       classifies every argv before proc.ts runs it (section 4)
    core/clock.ts       now(), and sleep() used only by poll.ts
    core/poll.ts        until(), stable(): the only waits in the harness
    drivers/koko.ts     CLI wrapper (2a)
    drivers/kh.ts       helper wrapper (2b)
    drivers/apps.ts     launch/quit/new window (2c); drivers/app-catalog.ts the per-app table
    drivers/desktop.ts  agent-desktop wrapper (2d)
    drivers/registry.ts owned windows and pids
    oracles/state.ts    schema 6 types, parse, queries
    oracles/join.ts     koko window key <-> CG window id
    oracles/frames.ts   zone rects, accordion offsets, tolerances, plain-words diffs
    oracles/events.ts   `log stream` capture, per-scenario slices, line parser
    oracles/desk.ts     invariants: nothing parked visible, owner windows untouched
    safety/backup.ts    state.json + settings.json backup and restore
    safety/restore.ts   restore file, plan, replay
    safety/preflight.ts read-only refusals
    safety/owner.ts     owner-input watch
    safety/signals.ts   SIGINT/SIGTERM
    dsl/scenario.ts     scenario(), t.step(), t.check(), fixtures, filters
    report/{model,markdown,json}.ts
    **/*.test.ts        self-tests next to each module (section 7)
  scenarios/<family>/S-<family>-<nn>-<slug>.scenario.ts
```

`package.json` scripts:

```json
{ "e2e": "bun src/run.ts", "e2e:restore": "bun src/restore-cli.ts", "e2e:build": "bun src/build-kh.ts",
  "test": "bun test", "typecheck": "tsc --noEmit" }
```

`kh` is built by `swiftc -O -o e2e/.build/kh e2e/native/kh/*.swift` (the existing `.gitignore` rule `.build/` already covers `e2e/.build/`). `run.ts` rebuilds it when a source's sha256 differs from the stamp in `e2e/.build/kh.sha`. Its path and stamp go into the report header. Add `e2e/node_modules/` and `e2e/out/` to `.gitignore`.

The live suite is a plain script (`bun run e2e`), never `bun test`. So `bun test` cannot drive the desktop even when someone forgets an env var: no gate variable is needed, and `scenarios/` sits outside the test root. A self-test fails if any `*.scenario.ts` matches bun's test globs.

relay-lite: `.agent-relay-lite/config.json` runs only Swift checks today. The e2e tickets carry `cd e2e && bun test && bun run typecheck` in their own acceptance criteria. Whether to add the same pair to `checks.suite` for every Issue is an owner call (Q4). Everything there runs on fakes, needs no desktop, and takes a few seconds.

Persistent harness data that must survive a crash or a worktree removal lives outside the repo, in one root that any checkout finds: `~/Library/Application Support/koko-spaces-e2e/` with `pending/` (backup plus restore file of the run in progress), `done/<runId>/` (the last 5 kept) and `kh-stamp`. Reports go to `e2e/out/<runId>/` (gitignored), plus `e2e/out/latest`, a symlink. Removing a worktree deletes them (CLAUDE.md rule 7), see Q7.

## 2. Drivers, and who owns which action

| Action | Owner | Why that owner |
|---|---|---|
| Hotkeys (⌃⌥⌘digit, ⌃⌥⌘⇧digit, ⌃⌥⌘F1-F9, N, M, 0, B, C, L, arrows), Esc in build mode | `kh key` | Session-level CGEvent at `.cghidEventTap`, the known-good path for Carbon hotkeys. agent-desktop `press` posts to a pid and is unverified against global hotkeys (research 06 §2). `kh` checks focus in the same process right before posting |
| Title-bar drags, divider drags, ⇧-drags | `kh drag` | agent-desktop `drag` has no modifier option and cannot hold input across calls (research 06 §2) |
| Click on bare desktop (sets koko's focused display) | `kh click --desktop` | Physical click; same precondition as `pointer.swift` |
| Window frame read/set, focus, close, minimize by CG id; focused window; grab point | `kh` | `ax.swift`/`probe.swift` ported. One fast process, private `_AXUIElementGetWindow` for exact ids |
| Fixture building (workspaces, templates, variants, seats, rules, placing windows by key) | `koko` CLI | Deterministic, answers with a revision, no focus needed (brief decision 8) |
| koko's status menu read, build panel and name-prompt buttons, Delete alert | `agent-desktop` headless (`snapshot`, `click @ref` as AXPress) | Semantic, no cursor, no keys, no focus steal. Never `--headed` (section 4) |
| Screenshots | `agent-desktop screenshot --screen N` | Already granted Screen Recording; fallback `screencapture -x -D n` |
| Launch, quit, new window of apps | `apps.ts` (`open -g`, AppleScript for Chrome/Finder, `code -n`) | Per-app recipes from research 07; no keystrokes |

Rule: a scenario step names its driver. A gesture driver (key, drag, click, panel click) is used when the gesture is what the step tests. Otherwise the CLI is used.

### 2a. `drivers/koko.ts`

The CLI is called by its real path (`~/.local/bin/koko`, resolved once and checked to point into `~/Applications/koko.spaces.app`). Every mutation gets `--json`.

```ts
type ExitCode = 0 | 1 | 2 | 3 | 4 | 5 | 69;
type KokoError = { code: string; message: string; choices: string[] };
type Reply = { ok: boolean; app?: string; protocol?: number; revision?: string; changed?: boolean; dryRun?: boolean;
  display?: string | null; focusOnly?: boolean; messages?: string[];
  workspace?: { id: number; number: number | null; name: string } | null; error?: KokoError };
type KokoResult = { argv: string[]; exit: ExitCode; reply: Reply; ms: number };
type Ping = { app: string; pid: number; protocol: number; ready: boolean; revision: string; trust: "trusted" | "untrusted" | "revoked" };

interface Koko {
  ping(): Promise<Ping>;                          // throws KokoDown on exit 69
  state(): Promise<KokoState>;                    // refuses source:"file" while a scenario runs
  mutate(args: string[], o?: { ifRev?: string; dryRun?: boolean }): Promise<KokoResult>;
  // thin typed sugar over mutate:
  switchTo(ws: WsSel, o?: { display?: DisplaySel; ifRev?: string }): Promise<KokoResult>;
  newWorkspace(name: string, display: DisplaySel): Promise<KokoResult>;
  template(name: string, display: DisplaySel): Promise<KokoResult>;
  variant(sel: string | number, display: DisplaySel): Promise<KokoResult>;
  zone(n: number, window: WindowKey): Promise<KokoResult>;
  send(ws: WsSel, window: WindowKey): Promise<KokoResult>;
  focus(window: WindowKey): Promise<KokoResult>;
  waitRevision(from: string, capMs?: number): Promise<{ revision: string; ms: number } | { timedOut: true; ms: number }>;
  has(cmd: KokoCommand): boolean;                 // from the capability probe (section 8)
}
```

- Exit codes map to outcomes: 0 ok; 3 `KokoRefused` (the step fails and the report quotes `error.message` and `choices`); 4 `not_trusted`/`not_ready`/`shutting_down` aborts the run (trust lost mid-run is not a scenario bug to report 40 times); 5 `revision_conflict` (below); 69 `KokoDown` (the scenario fails with "koko stopped answering", new `KokoSpaces-*.ips` crash reports are collected, koko is relaunched, and the next scenario rebuilds its start); 2 is a harness bug and throws.
- `--if-rev`: fixture steps pass the revision of the last state they read. On conflict the driver re-reads the state, writes the difference into the step ("between reading and acting, VS Code window 7 joined workspace 2") and retries once. A second conflict fails the step. This conflict retry is a settle, not an assertion retry.
- Readiness: `ping` polled every 100 ms until `ready && trust === "trusted"`, cap 15 s after a launch.
- `waitRevision` polls `ping` (cheaper than `state`) every 100 ms, cap 3 s by default.
- `--dry-run` is used once in preflight (`koko switch 1 --dry-run --json`) to prove the mutation path answers without changing anything.

### 2b. `kh`, the Swift helper

One binary, JSON on stdout, exit 0 ok, 1 failed/not found, 3 REFUSED (stderr `kh: REFUSED <reason>`), 64 usage. Coordinates are CG points (top-left of the main display), the same space as `koko state` and agent-desktop (research 06 §4).

```
kh displays                           {"displays":[{"cgId","uuid","main","name","frame":{x,y,w,h},"visible":{...}}]}
kh windows [--pid P] [--titles]       {"windows":[{"id","pid","bundle","layer","onscreen","frame","title"?}]}
kh frame <cg>                         {"id","frame","minimized","axFound"}
kh set-frame <cg> x y [w h]           {"ok","frame"}           (AX position then size; reads back)
kh focused                            {"bundle","pid","window":<cg>|null}
kh focus <cg> [--cap-ms 2000]         {"ok","focused":{...}}   (raise + main + frontmost, waits until `focused` agrees)
kh close <cg> | minimize <cg> | unminimize <cg>
kh key <combo> (--expect-window <cg> | --expect-koko | --global) [--allow-protected]
                                      {"ok","postedAt","focusedAtPost":{...}}
kh drag --from x,y --to x,y [--mods shift] [--steps 40] [--step-ms 15] [--down-ms 200] [--dwell-ms 300]
        [--expect-window <cg>] [--allow-protected]
kh grab <cg>                          {"point":{x,y}|null,"role","tried":[{x,y,role}]}
kh click x,y --desktop                desktop-only click; refuses if the point hits a window
kh unsaved <pid>                      {"windows":[{"id","edited","sheet","dialog"}]}
kh session                            {"locked","displayAsleep","hidIdleS","ax","postEvent","screenCapture",
                                       "wm":{"tilingEdge","tilingTop","tilingOption","stageManager","clickWallpaper"}}
kh selftest                           pure checks of the combo parser and guard tables, no events posted
```

- Combos: `ctrl+alt+cmd+2`, `ctrl+alt+cmd+shift+3`, `ctrl+alt+cmd+f2`, `ctrl+alt+cmd+right`, `esc`. Digits use ANSI positions (kk.py's DIGIT map). F1-F9 use virtual key codes 122,120,99,118,96,97,98,100,101, so the MacBook's media-key default (fn) does not matter. Flags go on keyDown/keyUp. Unverified: Carbon accepts a flags-only event without separate modifier flagsChanged events; `kh` posts flagsChanged down/up around the key as well if the first run shows a miss.
- Drag: mouseMoved at the start point, wait `down-ms`, leftMouseDown, `steps` leftMouseDragged events `step-ms` apart, `dwell-ms` over the target (koko's highlight needs a hover), leftMouseUp. With `--mods shift`, a shift flagsChanged goes down before mouse-down, every mouse event carries `.maskShift`, and shift comes up after mouse-up. A divider drag is the same subcommand from the divider point.
- Grab point (the maximized-Chrome and KokoBrain pain, research 04 §4): `kh grab` hit-tests candidate points in the top 28 pt band (x at 50%, 35%, 65%, 20%, 80%, y at +6/+12/+20) with `AXUIElementCopyElementAtPosition`. It takes the first point whose element is the window itself, its title, or a toolbar group, and never an AXButton, AXTextField, AXTabGroup, AXRadioButton or tab. `point: null` means "no grabbable title bar": the scenario uses the hotkey or CLI path and records CHECK for the drag step. It never guesses.
- Focus verification lives inside `kh key` (section 4): the TS side checks first, and `kh` re-checks immediately before `CGEventPost`, so no other process gets a turn in between.

### 2c. App control (`drivers/apps.ts`, `drivers/app-catalog.ts`)

```ts
type QuitPolicy = "never" | "if-no-windows" | "if-clean" | "launched-only";
type AppSpec = { key: AppKey; name: string; bundleId: string; path: string; tech: "native" | "electron";
  singleWindow: boolean; minWidth?: number; settle: "normal" | "slow"; quit: QuitPolicy;
  newWindow?: { kind: "open-args" | "applescript" | "cli"; build(title: string): string[] };
  close: "ax-close" | "applescript-by-title" };
```

Catalog rows (from research 07; `quit` is a proposal the owner confirms, Q6): herdr `never`; t3 `never`; finder `never` (close own windows only); chrome `if-no-windows` (new window `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-c1</title>"`); vscode `if-no-windows` (`code -n /tmp/koko-e2e/<name>`, an empty folder, so nothing to save); github-desktop, whatsapp `if-clean`; claude, chatgpt (`com.openai.codex`), kokobrain, todoist, kitty `if-clean`. Minimum widths 960/800/600 for GitHub Desktop/KokoBrain/Claude. `settle: "slow"` for every Electron app and kitty.

```ts
interface Apps {
  launch(app: AppKey): Promise<OwnedApp>;                      // `open -g -b`: no focus steal
  newWindow(app: AppKey, title: string): Promise<OwnedWindow>; // register-before-use
  closeWindow(w: OwnedWindow): Promise<"closed" | "already gone" | "blocked">;
  ensureNotRunning(app: AppKey): Promise<{ quit: true } | { skipped: string }>;  // owner apps, with checks
  quitOwned(a: OwnedApp): Promise<void>;
}
type OwnedApp = { app: AppKey; pid: number; lstart: string; launchedBySuite: boolean };
type OwnedWindow = { app: AppKey; cg: number; pid: number; lstart: string; title: string; key?: number /* koko window key */ };
```

- Register before use: the restore file gets the pid (with `ps -o lstart=`) before any command names it, and the CG id before the window is used. A new window is the one CG id that appeared for that pid with the expected title (AX title through `kh`). Zero or two candidates fail the setup step and nothing gets closed: the old rule of refusing to guess.
- A launch that restores the owner's old windows (the iTerm lesson) records them as "came with the launch". They are closed only by quitting the app, and only when the suite launched it.
- `ensureNotRunning` on an app the owner had running before the suite (owner decision 2): first `quit` policy; `never` gives SKIP. Then `kh unsaved <pid>`: an edited window, a sheet or a dialog gives CHECK "left running: <reason>". Next, a `relaunch` entry goes into the restore file. After that comes the Apple Event `quit`, then a wait (cap 10 s) for the pid to exit. If a save dialog appears, the harness stops, presses nothing and records CHECK. It never force-kills an owner app. Unverified: which AX attribute carries the edited mark for each app (Electron apps may not set one, which is why their policy is `if-no-windows`).
- Relaunch at the end with `open -g -b <bundle>`, then wait for a first window (cap 30 s). An app that shows no window there gives CHECK.

### 2d. agent-desktop (`drivers/desktop.ts`)

- `menu(): Promise<MenuRow[]>` runs `agent-desktop snapshot --app koko.spaces --surface menu-bar-extras -i`. It yields workspace rows (`n · name · k windows`), "N Hotkeys Unavailable…", the trust warning and Debug > Tracked windows (`bundle · title · cgid · Workspace N`; the harness keeps only bundle, cgid and the workspace, never titles in the report).
- `panel(): Promise<PanelTree | null>` snapshots koko's windows titled "Build mode", "New workspace" and so on. `press(name: string, within: "Build mode" | ...)` re-snapshots, finds the ref by AX name and runs `click @ref` (AXPress). A STALE_REF error re-snapshots once. Only errors with `retry: "safe"` are repeated, at most twice. Unverified (research 06 §3): whether the build panel and its segmented accordion pickers appear in the AX tree. If they do not, scenarios that need them SKIP with that reason.
- `shot(name, screen: "main" | "external" | number): Promise<string>` writes `e2e/out/<runId>/shots/<scenario>-<checkpoint>.png`.

## 3. Oracles

| Question | Oracle | Tolerance / note |
|---|---|---|
| Which workspace each display shows; members, placement, zone number; zones and accordion marks; variants; showingAll; focusedDisplay | live `koko state` (schema 6, `source:"live"`) | exact |
| Where a window physically is | `kh frame <cg>` (AX), `kh windows` (CG) | zoned: x, y, w, h ±2 pt (Electron ±4 pt); app minimum: when `minWidth > zone width`, expect x at the zone's left edge ±2 and width = minWidth ±2. Recorded as a fact ("GitHub Desktop is 960 wide in a 735 zone, spills 225 pt"), as the spec says the app keeps its size |
| Parked | `kh windows` frames vs every display frame | "not visible" = overlap with every display ≤ 2 pt on one axis. The parked y is never asserted (macOS moves it up by 27-51 pt) |
| Round trip (away and back) | frame before vs after | ±2 pt |
| Accordion | `frames.accordion(zoneRect, n, i, padding=30, axis)` per `docs/spec/zones-drag-and-snap.md` (lead i×p, trail (n−1−i)×p, front keeps ≥ 120 pt) | ±2 pt |
| Did koko handle the gesture, in what order, was a park dropped | events log slice | line present / absent |
| What the owner sees | screenshot at named checkpoints | for the report; never judged automatically |
| koko's tracked window ↔ CG id | `oracles/join.ts` | see below |

Zone rect: `frames.zoneRect(display, zone, barTopInset)` = the display's `visibleFrame`, its top cut by `barTopInset` (which the harness pins, see Q1), times the zone fractions. One function, so if the first run shows that `visibleFrame` already leaves out the inset, the fix is one line (risk R5). The harness never re-derives park corners or variant geometry: those are unit-tested in Swift.

Join: the read model has window keys but no CG ids. `join(state, cgWindows, registry)` matches by bundle id plus title for owned windows (titles are unique by construction: `koko-e2e-c1`, the folder name), and by bundle id for single-window apps (Herdr, GitHub Desktop, Claude…). Anything else is cross-checked against the Debug menu's `cgid · Workspace N` rows. An ambiguous match makes the checkpoint CHECK ("cannot tell which Chrome window koko means"), never a guess.

Events log: one `log stream --level info --style ndjson --predicate 'subsystem == "dev.diegorv.koko-spaces"'` starts with the session, before any input, because the stream takes a moment to start. Each line is parsed to `{ts, category, n?, kind?, queued?, shownBefore?, shownAfter?, effects?, raw}`. Scenario boundaries are wall-clock marks, and each scenario's slice goes to `logs/<id>.events.ndjson`. `t.log.waitFor(/^#\d+ switchToNumber 3/, { after: mark, capMs: 3000 })` is the "koko handled it" handshake. Any `dropped park`, `effect not carried out` or error-level line in a slice is listed in the scenario's narrative. It counts against the scenario only when a checkpoint declares it.

Settle, with no bare sleeps (`core/poll.ts` is the only caller of `sleep`; a self-test greps for others):

```ts
until<T>(probe: () => Promise<T | undefined>, o: { everyMs: number; capMs: number; what: string }): Promise<Settled<T>>
stable(cgIds: number[], o: { reads: number /* 2 normal, 4 slow */; everyMs: 150; capMs: 3000 | 8000; epsilon: 1 }): Promise<Settled<Frames>>
type Settled<T> = { ok: true; value: T; ms: number } | { ok: false; last: T | undefined; ms: number; what: string };
```

The order after an action: (1) a CLI mutation already returns a revision; for a gesture, `waitRevision(before)` when the step expects a change, or the events-log line for steps expected to change nothing (positive control: "koko handled ⌃⌥⌘2, and the revision did not move"). (2) `stable()` on the windows the step affects. A cap hit does not fail the step by itself: the step becomes CHECK "still moving after 8 s", and the checkpoints judge the last read. Each settle's ms goes into the report.

`oracles/desk.ts` invariants run after every scenario, and wherever a checkpoint asks for them: `nothingParkedVisible()` and `ownerWindowsUntouched(baseline)`. The second checks owner windows that are not in the scenario's declared "may move" list, so Herdr moved by a scenario is expected, and Chrome moved by none is a FAIL.

## 4. Safety

Backup and restore (`safety/backup.ts`):
1. Preflight refuses when `koko-spaces-e2e/pending/` exists: "a backup from run <id> was never restored; run `bun run e2e:restore`".
2. Quit koko (Apple Event; koko unparks every window), then wait until its pid exits and `socket/koko.sock` is gone, cap 10 s.
3. Copy `state.json` and `settings.json` into `pending.tmp/`, recording `{name, absent, size, sha256}` per file. Write `manifest.json` (`runId`, git sha with a dirty flag, koko app version, apps running at start, owner window baseline), fsync, and rename `pending.tmp/` to `pending/`. Only then delete both live files.
4. Fresh start: write the pinned `settings.json` (Q1), then launch koko and wait for `ping` ready.
5. Restore: validate and stage all declared backup payloads before quitting koko. Preserve the current defaults and displace the current support-folder entries except `socket/`. Verify each staged file before renaming it into place and import only the verified staged defaults. A file that was absent stays absent. Essential file/defaults failures skip koko relaunch and re-homing, retain `pending/` for retry and allow independent cleanup. The restore contract in the real-e2e spec and Issue 02 gives the detailed order.

Restore file `pending/restore.json` (aerospace pattern 9: atomic rewrite on every add, entries written before use):

```ts
type Entry =
  | { kind: "window"; cg: number; pid: number; lstart: string; app: AppKey }
  | { kind: "pid"; pid: number; lstart: string; comm: string; app: AppKey }   // launched by the suite
  | { kind: "relaunch"; app: AppKey; bundleId: string }                       // owner app the suite quit
  | { kind: "tmpdir"; path: string } | { kind: "caffeinate"; pid: number; lstart: string };
```

The replay order is fixed: stop input; close owned windows (only when the CG id is still there with the same pid and lstart; "already gone" is fine); quit suite-launched apps (Apple Event, then TERM for kitty, only with matching lstart); restore the files (step 5); relaunch the owner's apps; leftovers diff; release caffeinate; retire `pending/`. Teardown and `e2e:restore` share `restorePlan(file, current)` (pure) and `runPlan` (keeps going past a failing step). `--dry-run` prints the plan. Every replay step is input-free (no keys, clicks or drags), so it is safe even while the owner is at the Mac.

Herdr guard, in three layers. Enforcement lives in code between the test and the desk:
- `kh` (the authoritative layer, at post time): `protected = {dev.herdr.app, dev.herdr.core, com.t3tools.t3code}`. `key` refuses (exit 3) when the front app is protected, unless `--allow-protected` is given. `--expect-window <cg>` refuses unless the focused window is that id. `--expect-koko` refuses unless the front pid is koko's (name prompt, alert). `--global` is accepted only for combos carrying all of ⌃⌥⌘. `click --desktop` refuses any point that hits a window. `drag` refuses a start point on a protected window unless `--allow-protected` (moving Herdr is allowed, typing into it never is).
- `drivers/kh.ts`: `press(combo, target)`, where `target` is `{ window: OwnedWindow } | { koko: true } | { global: GlobalHotkey }`. A global press first focuses an owned "keyboard sink" window (a Chrome `data:` page of the suite's own). So if a hotkey were not registered, the key would land in a throwaway and never in Herdr. After every global press, the matching `hotkey <kind>` events line must appear (cap 2 s). If it does not, the run aborts: a key may have reached an app.
- `core/guard.ts`, over every argv before `proc.ts` runs it: `osascript` only from the builders in `apps.ts`, and never a `quit` of a `never` app. `kill` only for a registered pid whose lstart still matches. `agent-desktop` refuses `--headed`, `press`, `type`, `drag`, `mouse-*`, `key-*`, and `click` unless the ref came from a koko.spaces snapshot. `defaults write` refused. Any `koko` mutation is refused while no `pending/` backup exists (the owner's real state is never mutated). Refusals throw `Refused`, which fails the step and appears in the report. A self-test asserts that `proc.ts` is the only importer of `Bun.spawn`/`node:child_process`.

Herdr is placed with `koko zone --window <herdrKey>` / `send --window` by default. A real ⌃⌥⌘F-n with Herdr in front (`--allow-protected` plus a hotkey canary earlier in the run) is an owner choice (Q5).

Preflight (`safety/preflight.ts`). It only reads, and every refusal names the fix:
- no pending backup; screen unlocked, display awake (`kh session`);
- HID idle ≥ 60 s at start (the run is AFK);
- exactly two displays matching arrangement A by frame (main 1470×956 at 0,0; external 1920×1080 at −242,−1080). Roles `main` and `external` come from the frames, not from names;
- native tiling off: `com.apple.WindowManager` `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag` and `EnableTilingOptionAccelerator` all read 0 (a missing key means on, so it refuses), Stage Manager off, and `EnableStandardClickToShowDesktop` = 0 ("Click wallpaper to reveal desktop: Only in Stage Manager"). By default the harness refuses and does not write these (Q3);
- the terminal has Accessibility, post-event and Screen Recording (`kh session`); `agent-desktop status` reports granted;
- koko: the CLI resolves into the installed app, `koko --version`, `ping` gives trusted and ready, `state` gives `source:"live"` at schema 6, the capability probe (section 8), `switch --dry-run` answers, and the status menu has no "Hotkeys Unavailable" row;
- no SecurityAgent, UserNotificationCenter or universalAccessAuthWarn window on screen;
- exactly one Herdr window found; its pid, lstart and CG id are recorded for the guards;
- each catalog app is installed (a missing app SKIPs only the scenarios that need it);
- `caffeinate -d -i -w <harness pid>` registered in the restore file.

Owner input mid-run (`safety/owner.ts`): `kh.ts` stamps `lastOwnInputEnd` when each `kh key|drag|click` returns. A watcher polls `kh session` every 500 ms. When `hidIdleS < (now − lastOwnInputEnd) − 0.5` and no `kh` input call is in flight, someone else touched the keyboard or mouse. This needs no Input Monitoring grant; agent-desktop's headless AXPress and koko's own window moves make no HID events. Unverified: whether CGEvents posted at `.cghidEventTap` reset `HIDIdleTime`. The rule holds either way. On detection the harness admits no new experimental keyboard, pointer, AX, desktop, application or koko mutation. The process boundary rechecks the first latched reason after preparation and on retries. A fresh start also rechecks after quitting koko and before replacing files. The harness lets the in-flight call finish, records ABORTED ("you used the Mac at 14:32:05 during S-zones-02 step 4"), runs the input-free replay and writes the report. Reads and release remain available. Replay and probe-local cleanup retain the usual guard and ownership checks and run in their own asynchronous context. A suspended experiment still sees the abort if it resumes during recovery.

Signals (`safety/signals.ts`): on the first SIGINT or SIGTERM, set `aborting`, wait for an in-flight `kh` call (cap 5 s), replay, write the report, and exit 130 or 143. A second signal prints "restore not finished; run `bun run e2e:restore`" and exits. SIGKILL or a crash leaves `pending/`, which blocks the next preflight until `e2e:restore` runs.

## 5. Scenario DSL

```ts
// scenarios/zones/S-zones-01-halves-accordion.scenario.ts
import { scenario, fresh } from "../../src/dsl/scenario";

export default scenario({
  id: "S-zones-01",
  title: "Herdr on the left half, GitHub Desktop and VS Code stacked on the right",
  story: "The owner's workspace 1 on the AW2724HF: the terminal on one side, the two code tools sharing the other half as an accordion.",
  catches: "Accordion offsets wrong for an app with a 960 pt minimum; a drag into an accordion zone that snaps instead of joining the stack.",
  tags: ["zones", "accordion", "real-apps", "drag"],
  needs: { cli: [3, 4, 7, 9], apps: ["herdr", "github-desktop", "vscode"], panel: true },
  start: fresh(),                       // koko restarted on an empty state (section 4)
  mayMove: ["herdr", "github-desktop"], // owner windows this scenario is allowed to move
  leaves: "Workspace 'Code' shown on the AW: Herdr in zone 1, GitHub Desktop + the suite's VS Code window stacked in zone 2. Used by S-zones-02.",
  async run(t) {
    const aw = t.display("external");
    const ws = await t.step("Create workspace 'Code' on the AW", { driver: "cli", why: "setup; creating workspaces is S-ws-01's subject" },
      () => t.koko.newWorkspace("Code", aw.key));
    await t.check("code-shown-on-aw", "the AW shows 'Code'", () => t.expect.shown(aw, ws));

    await t.step("Arrange: pick Halves and mark zone 2 vertical accordion in the build panel", { driver: "panel", why: "the panel is how the owner marks an accordion; the CLI has no accordion mark" }, async () => {
      await t.keys.global("ctrl+alt+cmd+m");
      await t.panel.press("Halves");
      await t.panel.pressSegment("Zone 2", "↕");
      await t.panel.press("Done");
    });
    await t.check("zone2-accordion", "zone 2 of 'Code' is marked vertical accordion", () => t.expect.zone(ws, 2, { accordion: "vertical" }));

    const herdr = t.owner("herdr");
    await t.step("Put Herdr in zone 1", { driver: "cli", why: "no key may reach Herdr" }, () => t.koko.zone(1, herdr.key));
    const gh = await t.apps.window("github-desktop");
    await t.step("Snap GitHub Desktop into zone 2 with ⌃⌥⌘F2", { driver: "hotkey", why: "the owner's own move" },
      () => t.keys.press("ctrl+alt+cmd+f2", { window: gh }));
    const code = await t.apps.newWindow("vscode", "koko-e2e-code");
    await t.step("Drag the VS Code window by its title bar into zone 2", { driver: "drag", why: "a drop on an accordion zone must join the stack" },
      () => t.drag.titleBarInto(code, t.zoneCentre(ws, 2)));

    await t.check("herdr-left-half", "Herdr fills the left half of the AW", () => t.expect.inZone(herdr, ws, 1));
    await t.check("stack-of-two", "zone 2 holds GitHub Desktop and VS Code, offset 30 pt in key order", () => t.expect.accordion(ws, 2, [gh, code]));
    await t.shot("code-arranged", aw);
  },
});
```

- `t.step(text, { driver, why }, fn)` records text, driver, why, ms, settle and status. A thrown driver error fails the step, and the remaining steps of the scenario SKIP "because step N failed". `t.check(name, plainExpectation, judge)` names a checkpoint. `judge` returns `Verdict = { ok: boolean; expected: string; actual: string; seenBy: string; tolerance?: string; facts?: string[] }`. A failed check does not stop the scenario unless it is declared `{ gate: true }` (later steps depend on it).
- Every `t.expect.*` builds the plain-words sentences from data. A failure reads like this:

```
✘ stack-of-two: zone 2 holds GitHub Desktop and VS Code, offset 30 pt in key order
  expected  VS Code (front) at x 718, y 84, 942 × 912 on AW2724HF (zone 2 less 30 pt on top), ±2 pt
  actual    VS Code at x 718, y 54, 942 × 942: it fills the zone; koko state says placement zone 2, so the stack was not laid out
  seen by   AX frame of window 41234 after 4 reads held still (600 ms); koko state rev 68444:31
```

- Chaining: `start` is a `Fixture = { name: string; build(t): Promise<void>; holds(t): Promise<Verdict> }`. With `start: after("S-zones-01")`, the runner orders the scenario after that one. When the predecessor passed and `holds()` passes, the desk is carried forward ("Start: carried from S-zones-01, verified"). Otherwise `build()` rebuilds it with the CLI ("Start: rebuilt, because S-zones-01 failed or was filtered out"). Every carried start must have a `build`, so `--only` always works. `fresh()` restarts koko on an empty state; families start fresh, scenarios within a family carry.
- Filters: `bun run e2e --only 'S-zones-*' [--tag drag] [--skip-tag slow] [--list] [--plan]`. `--list` prints ids, titles and `needs`. `--plan` runs the preflight and prints the order, carry or rebuild per scenario, and the SKIPs with reasons, without touching the desk.
- Retries: none on checkpoints or gestures (a repeated hotkey or drag can act twice). Bounded waits only: `until`/`stable` caps, one `revision_conflict` retry, at most two agent-desktop `retry:"safe"` repeats, one STALE_REF re-snapshot.
- Scenario lint (a self-test): an id that is unique and matches its file name; non-empty `story`, `catches` and `leaves`; every step with a `driver` and a `why`; no step after the last checkpoint other than a screenshot; a `mayMove` list for any scenario that touches owner windows.

## 6. Report

`e2e/out/<runId>/`: `report.md` (the owner reads it), `report.json` (an agent parses it), `shots/*.png`, `logs/<id>.events.ndjson`, `logs/harness.ndjson` (every argv, exit and ms, with titles redacted).

`report.md`:
1. Header: date, git sha (with a dirty flag), koko app version and protocol, `kh` stamp, displays, preflight info, total time, verdict (PASS / FAIL / CHECK / ABORTED).
2. Summary table: `| Scenario | Title | Result | Checks ✔/✘/? | Time |`.
3. One section per scenario: title, Story, Catches, Start (carried or rebuilt and why), then numbered steps (`1. Snap GitHub Desktop into zone 2 with ⌃⌥⌘F2 (hotkey: the owner's own move) settled in 410 ms`), each followed by its checkpoints (`✔ herdr-left-half: Herdr fills the left half of the AW: x −242, w 960 ±2`), with failures in the three-line form above, screenshot links inline, notable events-log lines, and "Leaves".
4. Leftovers: owner windows moved without being in a `mayMove` list (id, app, before → after frame), apps running at start that are not running now, owned windows still open, a `state.json`/`settings.json` sha mismatch after restore, new crash reports, `*.bad` files.
5. Recovery and teardown: both reports list each stage, its target, category, status, diagnostic and next action. Scenario verdict and counts remain visible. An essential recovery failure makes the run FAIL. A retirement failure makes it CHECK unless FAIL or ABORTED takes precedence. Optional cleanup warnings retain the scenario result.

`report.json` (schema 1):

```json
{ "schema": 1, "runId": "20261123-142501-afc6092", "verdict": "FAIL",
  "git": { "sha": "afc6092", "dirty": false }, "koko": { "app": "0.4.0 (57)", "protocol": 1 },
  "counts": { "PASS": 9, "FAIL": 1, "CHECK": 2, "SKIP": 1 },
  "scenarios": [ { "id": "S-zones-01", "title": "…", "tags": ["zones"], "status": "FAIL", "ms": 48210,
    "start": { "kind": "fresh" }, "skipReason": null,
    "steps": [ { "n": 4, "text": "…", "driver": "hotkey", "why": "…", "status": "PASS", "ms": 620,
      "settle": { "kind": "frames", "ms": 410, "capped": false },
      "checks": [ { "name": "stack-of-two", "status": "FAIL", "expected": "…", "actual": "…",
        "seenBy": "…", "tolerance": "±2 pt", "facts": [], "shot": "shots/S-zones-01-code-arranged.png" } ] } ],
    "events": "logs/S-zones-01.events.ndjson" } ],
  "leftovers": { "ownerWindowsMoved": [], "appsNotRelaunched": [], "ownedStillOpen": [], "restoreMismatch": [], "crashReports": [] },
  "teardown": ["close window 41234: closed"] }
```

The Markdown is rendered from the same model (`report/model.ts`), so the two never disagree. A declared checkpoint with no result becomes `FAIL no result recorded`.

## 7. Harness self-tests (`bun test`, fakes only, no desktop)

Every module that decides something gets a sibling test with a fake `Run`, a fake clock and a fake filesystem root (a temp dir):
- `core/guard.test.ts`: every allow and refuse rule (Herdr/T3 quit, kill with an lstart mismatch, agent-desktop `--headed`, a mutation with no backup).
- `core/poll.test.ts`: stable after k equal reads, cap gives `ok:false` with the last read, epsilon.
- `safety/backup.test.ts`: byte-for-byte round trip, an absent file restored as absent, the tmp-then-rename order (a crash between steps leaves `pending/` intact), refusal over a pending backup, a sha mismatch reported.
- `safety/restore.test.ts`: plan order, newest first, "already gone" is fine, a reused pid is left alone, `--dry-run` prints without running.
- `safety/preflight.test.ts`: each refusal from canned `kh session` and `defaults` outputs (missing tiling key means on).
- `safety/owner.test.ts`: idle arithmetic, no false alarm during an in-flight call.
- `safety/signals.test.ts`: replay once; second signal prints the restore command.
- `drivers/koko.test.ts`: exit codes to outcomes, client-side error JSON, the capability probe, the conflict retry once.
- `drivers/kh.test.ts`: argv building, global press needs the sink and the log canary. Plus `kh selftest` run through a compiled binary when `e2e/.build/kh` exists (skipped otherwise, loudly).
- `drivers/apps.test.ts`: new-window identification (0, 1 or 2 candidates), quit policy decisions, `relaunch` entry written before quit.
- `oracles/state.test.ts` and `oracles/join.test.ts` on a schema 6 fixture built from the Issue 03 exact-JSON test.
- `oracles/frames.test.ts`: zone rect, accordion offsets, the min-width rule, failure sentences.
- `oracles/events.test.ts` on the line formats in `docs/spec/persistence-and-recovery.md`.
- `dsl/scenario.test.ts`: gate skips, a missing result is FAIL, carry vs rebuild, filters.
- `report/*.test.ts`: Markdown and JSON from one model fixture.
- Static checks: `no-spawn.test.ts`, `no-sleep.test.ts`, `scenario-lint.test.ts`.

## 8. cli-evolution Issues the harness needs

| Issue | Used for | If missing |
|---|---|---|
| 01 ping | readiness after launch, pid, trust, cheap revision polls | refuse the run |
| 02 engine request path | prerequisite of every other row (no command of its own) | n/a |
| 03 live state, schema 6 | revision, `windows[].key`, `zones[].number`, `focusedDisplay`, `variants`, `showingAll`, `displays[].name` | refuse the run |
| 04 switch `--display` `--if-rev` `--dry-run` | fixture switches, the preflight dry run, if-rev guarded setup | refuse the run |
| 07 new `--name --display` | every multi-workspace fixture | refuse the run |
| 09 send/zone `--window` | placing windows (Herdr especially) without focus or keys | refuse the run |
| 08 template / variant / save | applying layouts in fixtures; template scenarios' setup | SKIP the scenarios that declare it |
| 06 rename / delete / show-all | resetting between scenarios in one family, cleanup | SKIP the declaring scenarios |
| 05 send/zone front window | only the scenarios that compare the CLI with the hotkey | SKIP |
| 11 rules, prefer | app-rule and preferred-display scenarios | SKIP |
| 12 variant-add/rename/delete | variant (preset) fixtures | SKIP |
| 13 seat/unseat | seat fixtures without a window | SKIP |
| 14 focus by key | koko-aware focus before a hotkey (else `kh focus` via AX, which koko then observes) | fall back to `kh focus`, noted in the step |
| 15 move-workspace | display-family fixtures | SKIP |
| 10 skill | not needed | n/a |

Detection: preflight runs `koko <cmd> --help` for every command in the Contract (offline, no connection). Exit 0 means present; exit 2 with an unknown-command usage message means missing. The result is `Koko.has()`. The harness never falls back to keys or menus for setup, because that would bring back the fragility the CLI removes. A missing hard requirement refuses with "the installed koko lacks `koko new` (cli-evolution Issue 07); install a build that has it".

## 9. Risks and open questions

Risks (each verified on the first supervised run before relying on it):
- R1: Carbon hotkeys from flags-only CGEvents (`kh key`). The fallback is explicit modifier events.
- R2: `HIDIdleTime` behaviour under synthetic events. The rule tolerates both behaviours; confirm there are no false aborts.
- R3: the AX edited/sheet attributes per app for `kh unsaved`; Electron apps probably expose none.
- R4: whether the build panel and its accordion segments appear in agent-desktop snapshots. If they do not, accordion setup needs a CLI path, or the scenario SKIPs.
- R5: whether `displays[].visibleFrame` already leaves out `barTopInset` (one line in `frames.zoneRect`).
- R6: if koko refuses to quit, windows stay parked off-screen. The harness reports CHECK, tells the owner, and never `kill -9`s koko by itself.
- R7: the window key ↔ CG id join relies on titles and single-window apps; ambiguous joins become CHECKs.

Owner questions:
- Q1: a fresh `settings.json` = no file at all, or a minimal file with `barTopInset` and `focusBorderColor` copied from the backup? Recommended: the minimal file, because sketchybar's 54 pt inset changes every zone frame.
- Q2: after the restore, only report owner windows that moved, or also put them back at their baseline frames with AX?
- Q3: native tiling, Stage Manager and "Click wallpaper": refuse until set by hand (the default), or may the harness set them and restore them through the restore file?
- Q4: add `cd e2e && bun test && bun run typecheck` to relay-lite's `checks.suite` for every Issue, or only to the e2e tickets?
- Q5: may a real ⌃⌥⌘F-n ever be sent with Herdr in front, or is Herdr always placed by the CLI?
- Q6: confirm the quit policies in 2c (Chrome and VS Code `if-no-windows`; WhatsApp and GitHub Desktop `if-clean`).
- Q7: keep reports in `e2e/out/` (gitignored, lost if run from a worktree that is removed), or under `~/Library/Application Support/koko-spaces-e2e/runs/`?
