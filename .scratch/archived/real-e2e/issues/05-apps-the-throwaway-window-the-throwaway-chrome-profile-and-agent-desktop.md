# 05: Apps, the throwaway window, the throwaway Chrome profile and agent-desktop

**What to build:** The drivers that launch, open, activate and quit the owner's real apps, the throwaway windows the suite owns, and koko's own UI through agent-desktop. Nothing here touches the desk in the relay. Everything is checked with fakes.

- `src/drivers/app-catalog.ts`: one row per app. Each row has the bundle id, how to launch it, how to open a new window, how to quit it, its unsaved-work check (or "cannot tell"), its quit policy, and the values Issue 07's probe fills in (minimum width, where it reopens, settle time). Herdr and T3 Code are `never`.
- `src/drivers/apps.ts`, the app driver:
  - It launches apps in the background and opens new windows.
  - It activates an app with `NSRunningApplication.activate`, which the report labels "(⌘Tab stand-in)".
  - It quits an owner app only after its check passes, and writes the relaunch entry before any quit.
  - It applies the ownership rule: a pid counts as the suite's only when it was not running at the start and its `lstart` is after the run started.
- Chrome runs only in a throwaway profile (owner decision 12): a real Google Chrome with `--user-data-dir` under the run's temp folder. A pure preflight check refuses the run while a Chrome the run did not start is running.
- `native/KokoE2EWindow`: a small AppKit app with one window, a 1×1 minimum size, and a title and frame the suite sets. It is used only for path checks, and also as the canary sink of Issue 04's hotkeys-armed gate (see Notes).
- `src/drivers/desktop.ts`: agent-desktop, headless only. `snapshot`, `find`, `click @ref` and `screenshot`, never `--headed`.
- `src/drivers/registry.ts`: the suite's own apps and windows. Each entry is written to disk before the call that uses it.
- `src/drivers/wire.ts` builds the drivers together. It is also where Issue 04's hotkeys-armed gate gets its real koko pid, events-log wait and sink.

**Files:** e2e/src/drivers/app-catalog.ts, e2e/src/drivers/app-catalog.probed.ts, e2e/src/drivers/app-catalog.test.ts, e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/src/drivers/registry.ts, e2e/src/drivers/registry.test.ts, e2e/src/drivers/desktop.ts, e2e/src/drivers/desktop.test.ts, e2e/src/drivers/wire.ts, e2e/src/drivers/wire.test.ts, e2e/native/kh/Apps.swift, e2e/native/kh/main.swift, e2e/native/kh/SelfTest.swift, e2e/native/KokoE2EWindow/main.swift, e2e/native/KokoE2EWindow/Info.plist, e2e/src/build-native.ts, e2e/src/build-native.test.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts

**File notes:** New files: `app-catalog*.ts`, `apps*.ts`, `registry*.ts`, `desktop*.ts`, `wire*.ts`, `kh/Apps.swift` and `KokoE2EWindow/*`. Issue 04 owns `kh/main.swift` and `kh/SelfTest.swift`; this Issue adds the `kh app` dispatch and its selftest cases to them. Issue 04 owns `build-native.ts`; this Issue adds the `KokoE2EWindow` build to it. `core/guard.ts` is Issue 01's; this Issue adds the classifications listed in Notes. Not touched here: `safety/preflight.ts` and `safety/restore.ts` (Issue 02). Issue 06 wires this Issue's preflight check and registry entries into them, because 06 is the first Issue blocked by both 02 and 05.

**Blocked by:** 03, 04

**Status:** resolved

**Notes:**

- Spec: `.scratch/real-e2e/spec.md`. Read these sections:
  - Owner decisions 1, 2, 12 and 13.
  - "Decisions the implementer takes": typed text, `KokoE2EWindow`, ⌘Tab, owner input.
  - Architecture › "Drivers: who does what".
  - Oracles: menu rows read `"<name> · <n> windows"`.
  - Safety: the Herdr guard and "Run lock".
- Design:
  - `work/design/D1-harness.md` §2c (apps), §2d (agent-desktop), §4 (`Entry` kinds, the replay order, `core/guard.ts`) and §7 (the apps test list).
  - `work/design/D6-apps-come-and-go.md`, sections "Per-app recipes the harness needs" and "Unsaved-work checks".
- Research:
  - `work/research/07-real-apps.md`: bundle ids, AppleScript support, throwaway-window recipes, quirks.
  - `work/research/06-agent-desktop.md` §1–§5: envelope, refs, STALE_REF, `retry: "safe"`, the menu-bar-extras snapshot.
- Review:
  - `work/review/R2-correctness.md`: F2 (no synthesized ⌘Tab; `open -a` sends a reopen event as a Dock click does, `activate` does not), F7 (the panel's AX shape), F9 (agent-desktop has no visible frames), F10, F11, B11 (menu rows), B12 (Debug rows end with the workspace name).
  - `work/review/R3-safety-quality-slicing.md` §1: S1-3 (quits), S1-4 (Chrome), S2-9 (guard holes), S3-10 (privacy), S4 (VS Code recents, Finder reopen). Also §2.4 (why a throwaway window) and §3 "05".
- The relay never launches, activates or quits an app, opens a window or runs agent-desktop. It runs `bun run e2e:build`, `e2e/.build/kh selftest`, `e2e/.build/KokoE2EWindow.app/Contents/MacOS/KokoE2EWindow --selftest`, and `cd e2e && bun test && bun run typecheck`. Never run `bun run e2e`. `E2E_LIVE` is never set there.
- Names to reuse:
  - From Issue 01: `proc.ts` `Proc`, `guard.ts`, `poll.ts` `until`/`stable`.
  - From Issue 03: the koko driver's `ping`/`state` and the events oracle's line wait.
  - From Issue 04: `kh.ts`, `HotkeyArming`, `build-native.ts`.
  - Read the merged code and use the names they shipped.

Review corrections to D1 §2c and D6 (the spec and the reviews win):
- No synthesized ⌘Tab anywhere (spec, "Decisions the implementer takes"; R2 F2). `apps.activate(app)` is the only "⌘Tab to an app" path, and the step text it returns says so.
- Chrome is never the owner's Chrome. D1's Chrome row (`if-no-windows`, the owner's profile) and D6's `--restore-last-session` are gone (owner decision 12; R3 S1-4).
- D1's `if-clean` for Claude, ChatGPT, KokoBrain and kitty trusted AX marks that Electron apps do not set (R3 S1-3). Owner decision 2 still allows quitting any owner app except Herdr and T3 Code once its check passes. So those apps' checks answer "cannot tell" whenever the owner had them running, and the quit step becomes a CHECK.
- TextEdit and Calculator are not in the catalog (spec, "Decisions the implementer takes"). D6's TextEdit row is dropped.
- Apps are always addressed by bundle id: `open -b`, `tell application id "<bundle>"`. Never by name (R3 S2-9).

`registry.ts` (the ownership rule, D1 §2c and §4; R3 S1-3):
- `startSnapshot`: the apps running when preflight starts, read once with `ps -A -o pid=,lstart=,comm=` and the bundle ids from `kh app list` (below): `{ bundleId, pid, lstart }[]`. Also `runStart`, the run's start time.
- `isSuites(pid)` is true only when the pid is not in `startSnapshot` and its current `lstart` (`ps -o lstart= -p <pid>`) is at or after `runStart`, compared to the second. Before `kill`, a quit or a close, the current `lstart` must still equal the registered one. A reused pid is never touched.
- Types: `OwnedApp = { app: AppKey; pid: number; lstart: string; launchedBySuite: true }` and `OwnedWindow = { app: AppKey; cg: number; pid: number; lstart: string; title: string; cameWithLaunch: boolean }`.
- Entries use D1 §4's shapes: `{kind:"pid"…}`, `{kind:"window"…}`, `{kind:"relaunch"; app; bundleId}`, `{kind:"tmpdir"; path}`. The registry takes a `persist(entries): Promise<void>` at construction, which must write atomically and return only after the write. `register*` awaits it before returning, so nothing is used before it is on disk. Here tests pass a fake. Issue 06 passes Issue 02's restore file.
- `runTmp()`: `<os.tmpdir()>/koko-e2e-<runId>/`. It is registered as a `tmpdir` entry before it is created. Default taken: one temp root per run holds the Chrome profile, the VS Code folders and the Finder folders.

`app-catalog.ts`:
- Row type: `{ key: AppKey; name: string; bundleId: string; tech: "native" | "electron"; singleWindow: boolean; quit: "never" | "suite-only" | "after-check"; check: UnsavedCheck; launch: Recipe; newWindow?: Recipe; settle: "normal" | "slow"; protected?: true }`. The values the probe fills (`minWidth`, `reopensAt`, `launchToStateMs`, `chromeFirstRunSheets` and the like) come from `app-catalog.probed.ts`.
- `app-catalog.probed.ts` is a generated file. Issue 07's `bun run e2e:probe` rewrites it. This Issue creates it with every value `null` ("not probed") and one header comment naming its generator. Known values from research 07 go into the catalog rows and are not repeated in the probed file: GitHub Desktop 960, KokoBrain 800, Claude 600.
- `quit` meanings:
  - `never`: no quit, close or activate, ever.
  - `suite-only`: only instances the suite started exist or are touched.
  - `after-check`: a suite-started instance may be quit freely. An owner instance may be quit only when its check says `clean`.
- `UnsavedCheck` returns `{ clean: true } | { cannotTell: string } | { dirty: string }`. Only `clean` allows a quit.

| key | bundle id | quit | check (owner instance) | launch / new window | notes |
|---|---|---|---|---|---|
| herdr | `dev.herdr.app` (helper `dev.herdr.core`) | never | none | none | protected: never activated, focused, typed into or quit |
| t3 | `com.t3tools.t3code` | never | none | none | protected |
| finder | `com.apple.finder` | never | none | `tell application id "com.apple.finder" to make new Finder window to POSIX file "<runTmp>/finder-<name>"` | close only its own windows, by CG id |
| iterm2 | `com.googlecode.iterm2` | never | none | none | not used; listed so the guard knows it (D6: it restores owner windows) |
| chrome | `com.google.Chrome` | suite-only | none (throwaway) | see Chrome below | owner's Chrome must not run |
| vscode | `com.microsoft.VSCode` | after-check | `clean` iff the app has no window but the suite's and no shell (`zsh`, `bash`, `sh`, `fish`) among its descendant processes; else `cannotTell` | window: `code -n <runTmp>/vscode-<name>` if `code` resolves on PATH, else `open -n -g -b com.microsoft.VSCode --args -n <folder>` | Electron, slow; an empty folder has nothing to save |
| github-desktop | `com.github.GitHubClient` | after-check | `clean` iff exactly one window, no sheet or dialog, and no `git` descendant; else `cannotTell` | launch only | min 960; `koko state` can lag ~20 s after a launch (research 09 #30) |
| whatsapp | `net.whatsapp.WhatsApp` | after-check | `clean` iff exactly one window and no sheet or dialog (a call opens a second window); else `cannotTell` | launch only | process name starts with U+200E |
| claude | `com.anthropic.claudefordesktop` | after-check | always `cannotTell`: "may be answering or running a task" | launch only | min 600 |
| chatgpt | `com.openai.codex` | after-check | always `cannotTell`: "may be running an agent task" | launch only | Sparkle panel risk |
| kokobrain | `com.diegorv.kokobrain` | after-check | always `cannotTell`: "save model unknown" | launch only | min 800; own title bar |
| todoist | `com.todoist.mac.Todoist` | after-check | `clean` iff exactly one window and every window's subrole is `AXStandardWindow` (no quick-add panel); else `cannotTell` | launch only | never send ⌘N (quick add) |
| kitty | `net.kovidgoyal.kitty` | after-check | always `cannotTell`: "shells and jobs" | `open -n -g -b net.kovidgoyal.kitty --args --title koko-e2e-<name>`, a new process | no AppleScript; a suite kitty is quit by `kill -TERM <pid>` with the lstart rule |
| koko-e2e-window | `dev.diegorv.koko-e2e.window` | suite-only | none | `open -n -g e2e/.build/KokoE2EWindow.app --args --title <t> [--frame x,y,w,h]` | ends when its window closes |

- Default taken: Finder and iTerm2 are `never`. Owner decision 2 allows more, but no scenario quits them, and Finder relaunches itself.
- Default taken: the vscode, github-desktop, whatsapp and todoist checks are D6's rules. They read window counts, sheets and dialogs through `kh app unsaved`, and descendant processes through one `ps -A -o pid=,ppid=,comm=`. Issue 07's probe records which AX attribute, if any, carries an edited mark per app. A later Issue may tighten a check from that answer, never loosen one.
- Preflight info (owner decision 2: "Preflight lists the owner apps whose quit steps will be skipped unless the owner quits them first"). `apps.preflightInfo(startSnapshot)` lists every running catalog app whose policy is `never` or whose check answers `cannotTell` right now, each with its reason. It is pure over the snapshot plus the checks' inputs.

Chrome, the throwaway profile (owner decision 12):
- Profile: `<runTmp>/chrome-profile`.
- Launch and every new window: `open -n -g -b com.google.Chrome --args --user-data-dir=<runTmp>/chrome-profile --no-first-run --no-default-browser-check --new-window "data:text/html,<title>koko-e2e-<name></title>"`. With the same `--user-data-dir`, a second `open` hands the window to the running throwaway instance. The two switch names and the hand-off are from memory. Issue 07's probe records the first-run sheets and whether the hand-off holds.
- The suite's Chrome pid is the one Chrome process whose argv (`ps -o args= -p`) holds that `--user-data-dir`. It must also pass `isSuites`.
- AppleScript to Chrome (`tell application id "com.google.Chrome"`, for window titles and counts) is allowed only while that pid is the only Chrome running.
- Quit: the Apple Event `quit`, only under the same condition. The profile folder goes with the run's `tmpdir` entry.
- `chromePreflight(processes)` is pure. It refuses while any `com.google.Chrome` process runs whose argv lacks the run's `--user-data-dir`. At preflight that means any Chrome at all, with the message: "Quit Google Chrome before the run: the suite uses its own throwaway Chrome profile (owner decision 12)." Issue 06 wires it into Issue 02's preflight.

`apps.ts`:
- `launch(app)`:
  - Refuses a `never` app.
  - Runs the catalog's launch recipe with `open -g` (no focus steal).
  - Waits for the new pid (cap 10 s) and registers it (`pid` entry) before anything else names it.
  - Waits for its first window through `kh windows --pid` (cap 30 s for `slow`, 15 s for `normal`).
  - Registers every window that appeared with `cameWithLaunch: true` (the iTerm lesson, D1 §2c). Those are closed only by quitting the app, and only when the suite launched it.
- `newWindow(app, title)`:
  - The new window is the one CG id that appeared for that pid with the expected AX title.
  - Zero or two candidates fail the step, and nothing is closed (D1 §2c: refuse to guess).
  - It registers the `window` entry before it returns.
- `closeWindow(w)`: `kh windows close`, only when the CG id is still there with the same pid and lstart. It returns `"closed" | "already gone" | "blocked"`. "blocked" means a sheet appeared; nothing is pressed.
- `activate(app)`: `kh app activate --pid <pid>`, then a wait until it is frontmost (cap 2 s). It returns the step text `"activated <name> (⌘Tab stand-in)"`. It refuses protected bundles.
- `reopen(app)`: `open -b <bundle>`, the reopen Apple Event a Dock click sends (R2 F2). It returns `"opened <name> as a Dock click does (open -b)"`. It refuses protected bundles. Issue 07's probe compares it with a Dock click.
- `ensureNotRunning(app)` for an app the owner had running (owner decision 2; D1 §2c):
  - A `never` app gives `{ skipped: "never quit" }`.
  - Otherwise it runs the check. `cannotTell` or `dirty` gives `{ check: <reason> }` (the step is a CHECK).
  - Next it writes the `relaunch` entry through the registry and awaits it.
  - Then it sends the Apple Event `quit` (`osascript -e 'tell application id "<bundle>" to quit'`, 10 s timeout) and waits for the pid to exit (cap 10 s).
  - While it waits, a sheet or dialog seen through `kh app unsaved` stops it with CHECK "save dialog appeared; left running". Nothing is pressed or killed.
  - An Automation refusal (-1743) gives CHECK "Automation not granted for <name>".
  - It never force-kills an owner app.
- `quitOwned(a)`: for a suite app only (`isSuites`, lstart unchanged). The Apple Event `quit`, or `kill -TERM` for kitty. `cameWithLaunch` windows go with it.
- `relaunch(entry)`: `open -g -b <bundle>`, then a wait for a first window (cap 30 s). No window gives CHECK. Issue 02's replay or Issue 06 calls it.
- Every argv goes through `proc.ts`. `apps.ts` itself refuses any call on a protected bundle before the guard sees it, so there are two layers.

`kh app` (new `e2e/native/kh/Apps.swift`, dispatched from `main.swift`):
- `kh app list` gives `{"apps":[{"pid","bundle","name","activationPolicy"}]}` from `NSWorkspace.shared.runningApplications`.
- `kh app activate --pid <pid> [--cap-ms 2000]` uses `NSRunningApplication(processIdentifier:)` and `activate()`. It waits until frontmost, giving `{"ok","frontmost":{"pid","bundle"}}`. It refuses a protected bundle (exit 3, `protected_app`).
- `kh app unsaved --pid <pid>` gives `{"pid","windows":[{"id","subrole","sheet":bool,"dialog":bool,"edited":bool|null,"editedAttr":string|null}]}`. `sheet` means an `AXSheet` child. `dialog` means a window subrole of `AXDialog` or `AXSystemDialog`. `edited` is the first answer among the AX attributes the probe names. Until Issue 07 pins them, try `AXDocumentEdited` and `AXEdited` (names from memory) and print `null` when neither answers.
- Selftest: `"kh app refuses to activate a protected bundle"` (pure on the bundle id).

`KokoE2EWindow` (`e2e/native/KokoE2EWindow/main.swift`, `Info.plist`):
- An AppKit app with one titled, closable, miniaturizable, resizable `NSWindow`. `contentMinSize` is 1×1 and `isRestorable` is false. `applicationShouldTerminateAfterLastWindowClosed` returns true, so closing the window ends the process.
- `--title <t>` sets the title.
- `--frame x,y,w,h` (CG coordinates) opens it exactly there. The conversion uses the main screen's height, as `probe.swift` does.
- It does not activate itself.
- `--selftest` runs a pure table of CG-to-Cocoa frame conversions and exits 0 or 1.
- `Info.plist`: `CFBundleIdentifier` `dev.diegorv.koko-e2e.window`, `CFBundleName` `KokoE2EWindow`, `CFBundleExecutable` `KokoE2EWindow`, `LSMinimumSystemVersion`, `NSHighResolutionCapable`. Default taken: the bundle id is outside koko's `dev.diegorv.koko-spaces` prefix, so koko never takes it for itself.
- Build (in `build-native.ts`): `swiftc -O` into `e2e/.build/KokoE2EWindow.app/Contents/MacOS/KokoE2EWindow`. Copy the plist, then `codesign --force --sign - e2e/.build/KokoE2EWindow.app` (ad-hoc). Stamp `e2e/.build/KokoE2EWindow.sha` as for `kh`. `*.app` and `.build/` are already gitignored.
- Default taken: only `--title` and `--frame`. A self-resizing mode is out of scope (spec, Out of Scope). Other options belong to the scenario Issue that needs them.
- Use (spec): only where a scenario checks a code path that must not depend on where macOS opens a real app's window. Story steps use real apps.
- Default taken, and a reading of the spec to confirm: it is also the sink of the hotkeys-armed gate, see `wire.ts` below. D1 §4 used a Chrome `data:` page. A Chrome sink would leave a Chrome process running before the scenarios that launch Chrome, and Chrome would take any Chrome seat. A `KokoE2EWindow` sink opens, takes the canary and ends with its window.

`desktop.ts` (agent-desktop 1.3.1, headless only):
- Argv is built only from an allowlist: `snapshot`, `find`, `click <ref>`, `screenshot`, `status`, `list-displays`. Never `--headed`, `press`, `type`, `drag`, `mouse-*`, `key-*`, `set-value` or `right-click`. Issue 01's guard refuses them too.
- The envelope is `{"version","ok","command","data"|"error"}`, and `error.disposition.retry` decides retries. Exit 0 is ok, 1 a structured error, 2 an argument error (a harness bug).
- `menu()`: `agent-desktop snapshot --app koko.spaces --surface menu-bar-extras -i`.
  - Workspace rows are `"<name> · <n> window(s)"`. The number comes from the row's ⌃⌥⌘n shortcut, not the title (R2 B11).
  - The Delete submenu rows read `"<n> · <name>"`.
  - The Debug › Tracked windows rows are `app · title · windowID · <workspace name>` (R2 B12). `menu()` keeps the app, windowID and workspace name. Titles never reach the report or `harness.ndjson` (research 06 §5; R3 S3-10).
- `panel(title)`: a snapshot of koko's window with that title ("Build mode", "New workspace", …), or `null`.
- `press(name, within)`:
  - Re-snapshot, find the ref by AX name inside that window, then `click <ref>` (AXPress).
  - Refs come only from a koko.spaces snapshot taken in this call.
  - A `STALE_REF` gets one re-snapshot.
  - Only an error with `retry: "safe"` is repeated, at most twice (D1 §2d).
- `find(o)`: `agent-desktop find --app koko.spaces [--role] [--name] [--exact] [--first]`.
- `shot(name, display)`: `agent-desktop screenshot <path> --screen <index>`. `--screen` takes the index from `list-displays`, 0 = primary (`agent-desktop screenshot --help`). The index is found by matching `list-displays` bounds with `kh displays` frames.
  - The file goes under the run's report folder, `~/Library/Application Support/koko-spaces-e2e/runs/<runId>/shots/<scenario>-<checkpoint>.png` (spec, "Decisions the implementer takes"). Screenshots never go into the repo (R3 S3-10).
- `status()`: the permissions part of `agent-desktop status`, for Issue 02's preflight.
- Default taken: no context menus. A tile or variant context menu (AXShowMenu, `right-click` headless) is added by the scenario Issue that needs it, after Issue 07's probe shows it works (R2 F7).

`wire.ts`:
- `makeDrivers({ run, runId, persist, koko, events })` returns `{ koko, kh, apps, desktop, registry }`.
- It builds Issue 04's `HotkeyArming` from real parts:
  - `kokoPid` is the koko driver's `ping().pid`.
  - `waitLine` is the events oracle's line wait.
  - `sink()` opens a `KokoE2EWindow` titled `koko-e2e-sink` inside the visible frame of the focused display (from `kh displays` and live `koko state` `focusedDisplay`). It registers it, and `close()` closes it.
  - `reassert(display)` gives ⌃⌥⌘ plus the number of the workspace that display shows in live `koko state`, and the line `hotkey switchToNumber <n>`.

`core/guard.ts` app rules (R3 S2-9). Issue 01's guard already refuses `pkill`, `killall`, every `kill`, `rm`, `defaults write`, an `osascript` that names an app instead of its id, an `open` of Herdr or T3 Code, agent-desktop's `--headed` and input verbs, and every argv it cannot classify. This Issue adds classifications, so the app driver's argv pass and nothing wider does:
- `open -b <bundle>`, `open -g -b <bundle>` and `open -n -g -b <bundle> [--args …]` pass for a catalog bundle that is not protected. `open -n -g e2e/.build/KokoE2EWindow.app --args …` passes. `open -a` stays refused.
- `osascript -e 'tell application id "<bundle>" to quit'` passes for a catalog bundle whose policy is not `never`. The Chrome window-title and count reads and the Finder `make new Finder window` script pass in the exact forms `apps.ts` builds.
- `kill -TERM <pid>` passes only for a pid the registry holds whose current lstart matches. This narrows Issue 01's blanket refusal for the suite's own kitty; every other `kill` stays refused.
- `code -n <path under runTmp>`, `ps` reads, `codesign --force --sign - e2e/.build/KokoE2EWindow.app` and `plutil -extract … e2e/.build/…` pass.
- `agent-desktop` passes only with the verbs `desktop.ts` uses (above).
- `kh app activate`, `kh windows focus` and `kh windows close` are refused for a protected bundle, and `close` for a CG id the registry does not hold.

Test first (each fails before the change):
- `app-catalog.test.ts`:
  - `"every catalog row has a bundle id, a quit policy and an unsaved check, and herdr, t3, finder and iterm2 are never"`.
  - `"the probed file has a key for every value the catalog reads, all null before the probe"`.
- `registry.test.ts`:
  - `"each owned pid and window is persisted before the call that registered it returns"`: a fake `persist` that resolves late. The caller's next step must not start before it resolves.
  - `"a pid is the suite's only when it was not running at the start and its lstart is at or after the run start, and a changed lstart is never touched"`.
- `apps.test.ts` (fake `Proc`, fake `kh`, fake clock):
  - `"a new window is the one new window of that pid with the expected title, and zero or two candidates fail the step and close nothing"`.
  - `"windows that came with a launch are recorded as such and closed only by quitting the app the suite launched"`.
  - `"an owner app is quit only after its check says clean, and the relaunch entry is on disk before the quit is sent"`: the order of fake `persist` and fake `Proc` calls.
  - `"a check that cannot tell, or a dirty one, makes the quit a CHECK and sends no quit"`.
  - `"a save dialog during the quit wait stops the step as a CHECK and nothing is pressed or killed"`.
  - `"herdr and t3 code are never quit, closed, activated or reopened, whatever the call"`.
  - `"activate returns 'activated Google Chrome (⌘Tab stand-in)' and reopen returns the Dock-click label"`.
  - `"Chrome launches with --user-data-dir under the run's temp folder, and AppleScript and quit go to Chrome only while the throwaway pid is the only Chrome"`.
  - `"chromePreflight refuses while a Chrome without the run's --user-data-dir is running"`.
  - `"preflightInfo lists the running owner apps whose quit steps will be skipped, each with its reason"`.
  - `"a suite kitty is quit with kill -TERM on its registered pid, and never when its lstart changed"`.
- `desktop.test.ts`:
  - `"every agent-desktop argv is one of snapshot, find, click, screenshot, status or list-displays, and none has --headed"`.
  - `"press clicks only a ref from a koko.spaces snapshot of this call, re-snapshots once on STALE_REF and repeats only retry-safe errors, at most twice"`.
  - `"menu rows parse as name and window count, with the number taken from the shortcut"`.
  - `"Debug rows keep app, window id and workspace name, and no title reaches the report or the harness log"`.
  - `"a screenshot goes to the run's shots folder under Application Support, with the display's list-displays index"`.
- `wire.test.ts`:
  - `"the armed gate's sink is a KokoE2EWindow on the focused display, its re-assert is the digit that display shows, and the sink is closed after the canary"`.
- `guard.test.ts`:
  - `"the app driver's open, osascript, code, codesign and agent-desktop argv are classified, while open -a and a quit of a never app stay refused"`.
  - `"kill -TERM is allowed only for a registered pid whose lstart matches, and every other kill stays refused"`.
- `KokoE2EWindow --selftest`:
  - `"a CG frame converts to the Cocoa frame on the main display's height"`, including a frame on the AW2724HF at (-242,-1080).
- `build-native.test.ts`:
  - `"the KokoE2EWindow build writes an app bundle with its plist and a stamp, and an unchanged source skips swiftc"`.

- [x] Test first: every case named under Test first fails before the change and passes after.
- [x] `bun run e2e:build` builds `kh` and `e2e/.build/KokoE2EWindow.app`. `plutil -extract CFBundleIdentifier raw e2e/.build/KokoE2EWindow.app/Contents/Info.plist` prints `dev.diegorv.koko-e2e.window`.
- [x] `e2e/.build/kh selftest` and `e2e/.build/KokoE2EWindow.app/Contents/MacOS/KokoE2EWindow --selftest` both exit 0.
- [x] Guard: a static test asserts that no non-test source under `e2e/src/drivers/` (`*.test.ts` excluded) contains `open -a`, `pkill`, `killall`, `--headed` or `tell application "` (an app by name).
- [x] Guard: `bun test` never spawns `open`, `osascript`, `agent-desktop` or `kill` for real (every driver test uses a fake `Proc`; a check over the argv the fakes received).
- [x] `app-catalog.probed.ts` exists with every value `null` and a header naming `bun run e2e:probe` (Issue 07) as its generator.
- [x] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`.

## Comments

- 2026-11-24, from Issue 03 review (finding 4, a nit): `e2e/src/run.ts` finds each scenario's events-log slice by counting `unmet` calls, which depends on the runner calling `unmet` exactly once per scenario, in `selected` order. A runner change would put lines in the wrong slice without any test failing. If this Issue touches `dsl/runner.ts`, give it an `onScenarioStart(id)` hook (or put `events` marks into `ScenarioResult`) instead.

- 2026-11-24, from Issue 02 review (finding 8, a nit), passed on by Issue 04's review because this Issue wires kh into the runner: `e2e/src/safety/owner.ts` gives the owner-input reason as "you used the Mac at HH:MM:SS", without the spec's "during <scenario> step <n>", because the runner does not expose the running step. Add the scenario and step here.

- 2026-11-24, branch `issue/05-apps-the-throwaway-window-the-throwaway-chrome-profile-and-agent-desktop`: added `kh`-backed app drivers, the throwaway `KokoE2EWindow.app`, the throwaway Chrome profile, the agent-desktop driver, the guard rules and the null `app-catalog.probed.ts`. A fix round after review 1 tightened the guard's quit and Chrome rules and the app driver's window checks. Tests: full suite at ed32688 exit 0 (swift test 1129 tests in 80 suites; bun test 250 pass, 0 fail; typecheck pass). Reviews: round 1 APPROVED, round 2 APPROVED. Carried to Issue 06: the bare `open -b com.google.Chrome` reopen in `e2e/src/core/guard.ts` passes with any owned suite pid, not only a Chrome pid; needs the app in `guardFacts().ownedPids` and a refused row.
