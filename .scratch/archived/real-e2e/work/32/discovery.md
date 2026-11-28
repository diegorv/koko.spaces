# Issue 32 discovery

**What the logs say.** Run 1's restore file (`done/20261125-234806-63c3fbe/restore.json`) holds
`{kind: "pid", pid: 94779, app: "vscode"}` and its window 430145. So the `code -n` launch already registered
the `Code` process that owns the window (`apps.ts:218-219`, `newWindow` registers `w.pid`, the window's
owner, not the launcher's). The bug is in the replay: `restorePlan` (`restore.ts:116-163`) has no step for
`pid` entries, by design ("no step quits the suite's apps, so an abort leaves them running", `restore.ts:119-121`).
Nothing quits a suite-launched app at the end of a run, an abort or `e2e:restore`, and nothing lists it.

## Files that change

- `e2e/src/safety/restore.ts:102-163` - a `quit-apps` plan step for every registry `pid` entry, in every mode,
  right after `close-windows` (before koko's files, the owner-app relaunches and `run-temp`, so the temp folder
  moves only after the app that had it open quit). `ExecDeps` gets `quitApp` (Issue 05's `apps.quitOwned`).
  The executor counts quit / already gone, and pushes `"<name> (pid N) still runs: <why>"` to
  `leftovers.other` for any other end. Without a driver it reads the pid's lstart itself, so a gone app is not
  reported. The `restorePlan` comment changes.
- `e2e/src/safety/session.ts:84-87, 250` - a `quitApp` dep passed to the executor; `e2e/src/run.ts:203` wires
  `drivers.apps.quitOwned`.
- `e2e/src/restore-cli.ts` - wires `apps.quitOwned`. The registry gets `adopt(entries)` (`registry.ts`) so that
  in `e2e:restore` the guard's `ownedPids` (and `ownedWindows`) come from the restore file, as `run.ts:144-147`
  takes them from the live registry. Without it, `kill -TERM` of a crashed run's KokoE2EWindow is refused.
- `e2e/src/safety/fake-mac.ts` - `kh app list` lists extra apps; an Apple Event quit and `kill -TERM` end them.

## Plan, test first

1. `apps.test.ts`: "a VS Code opened with `code -n` in a step that then fails is quit by the teardown, and
   Leftovers names it if the quit fails". The fake desk gets `code` on the PATH. Copies "the teardown closes only
   the Chrome windows the suite opened" (`apps.test.ts:468`): plan in all three modes, executor with the real driver.
2. `session.test.ts`: a step registers a VS Code pid and throws; the teardown calls `quitApp` with it, and a quit
   that throws ends in `leftovers.other`. Copies "the abort replay closes the Chrome windows..." (`session.test.ts:172`).
3. `restore.test.ts:400`: the abort replay now quits the suite kitty through `quitApp` (the Issue reverses that test).
4. `restore-cli.test.ts`: a crashed run's VS Code (Apple Event) and KokoE2EWindow (`kill -TERM`) are quit behind
   the real guard. Copies "it closes the Chrome windows the restore file lists" (`restore-cli.test.ts:46`).

## Risks and defaults taken

- **Spec conflict, Issue wins.** spec.md "Decisions the implementer takes" says an abort leaves the apps the suite
  launched running; the Issue asks for a quit on the abort replay too. The quit is an Apple Event or `kill -TERM`
  on a registered pid with a matching lstart: no input, so it is still safe with the owner at the Mac. spec.md is
  left as it is; the owner may want to update that line.
- `apps.quitOwned` refuses an Apple Event quit while another instance of the bundle runs (the owner's VS Code
  started mid-run). That app is then named in Leftovers, never quit.
- A suite-launched Chrome (the owner's Chrome was not running at the start) is quit too, after its windows are
  closed. That puts the start state back, which matches owner decision 12.
- Report format: no change. `markdown.ts:122-124` already prints every `leftovers.other` item.
- The eight thin VS Code windows (side finding) are Issue 28's matter; nothing here.
