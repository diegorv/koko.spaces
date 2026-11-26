# 10 discovery: day-02, zones-01 and midday

Repeats `work/08/` (DSL, fixtures, fakes, `--list`, lint, step kit). Only what differs is listed.

## Files that change (under `e2e/`)

- `native/kh/Mouse.swift:13-16`: `click` takes `--desktop x,y` or `--dock x,y`; `clickDock` refuses `not_dock` unless the topmost on-screen window at the point (any layer) is `com.apple.dock`'s, a pure `dockClickRefusal`. `main.swift:29` usage line. `SelfTest.swift`: the Issue's row, plus the Dock's own window passing.
- `src/drivers/kh.ts:358`: `clickDock(p)`; `press` takes `{ pid, window }` for ⌘` (`--pid` with `--expect-window`, kh-types.ts:128). Tests in `kh.test.ts`.
- `src/core/guard.ts:185-191,271`: `kh mouse click` passes only with `--desktop x,y` or `--dock x,y` (`kh-click-mode`). Also, for the step bodies: `open -b com.google.Chrome file://<runTmp>/…` (:299), two Chrome scripts (24 `data:` tabs into the window titled `koko-e2e-B`; close the tab titled `koko-e2e-link`) (:242), and the Dock bounds read `snapshot --app Dock --surface dock --include-bounds --session koko-e2e-dock` in a scenario run, with any other verb under that session refused (:217). Tests in `guard.test.ts`.
- `src/drivers/apps.ts`: `chromeTabs(w, n)`, `openLink(name)` (writes `<runTmp>/<name>.html`, `open -b`), `closeChromeTab(title)`. `src/drivers/desktop.ts`: `dockItem(name)` → frame. Tests beside them.
- `src/drivers/koko.ts:345`: `zone(n, key, { seat })` → `--seat`.
- `scenarios/fixtures.ts`: `ROLES.chromeB` (`/koko-e2e-B/`), `WorkspaceFacts.variantShapes` (an inactive variant's zones and seats), `midday`. `morning.build`'s four `zone` calls get `--seat` (owner decision on Issue 10: setup builds seat with `--seat`; without it `morning.build` seats nothing live, and day-02 starts from it).
- `src/scenarios-test/fakes.ts`: variants (`variant-add`, `variant`, template by overlap, per-variant memory), `zone` seats only with `--seat`, `stateFile("midday")`. `testdata/state-midday.json` new.
- New `scenarios/day/day-02-a-focus-hour-and-a-second-chrome.scenario.ts`, `scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts`.
- Tests that assert changed lists: `scenario-list.test.ts`, `fixtures.test.ts` (morning argv gains `--seat`), `run.test.ts:69-77` (`--list`).

## Plan (test first, one commit each)

1. kh `--dock` + selftest → kh.test, guard.test. 2. Chrome/Dock driver forms → guard, apps, desktop tests. 3. `zone --seat`, honest fake seats, morning `--seat` → koko.test, fixtures.test. 4. Fake variants, `midday`, testdata → fixtures.test cases. 5. The two scenarios → scenario-list.test, run.test, lint, `--list`.

## Defaults taken

- `variant-add`, `template`, `variant` are workspace-scoped (the driver refuses `--display`, explicit-cli Issue 07): `midday.build` sends `--workspace 1` / `--workspace 4`, as Issue 08 did for `template`.
- Chrome-B is `apps.newWindow("chrome", "B")`: the recipe titles it `koko-e2e-B` (app-catalog `koko`).
- Step 8 presses Full and leaves build mode on; step 9 places Chrome-B, then presses Done (the Issue lets the step choose).
- Step 9's MB branch: no grab point or a refused drag falls back to `koko send 4` + ⌃⌥⌘F1 on the AW while building, and c12 is CHECK "drag not exercised".
- Which Chrome window took the link is read from the CG titles (the active tab's title, `koko-e2e-link`), and the link tab is closed at the end of step 13 so the roles bind by title again.
- c4 and c5 are measured inside step 4's run (before the drag and before the reopen), since checks judge after the whole run.
- `day-02` tags `["day", "full"]`, `zones-01` `["full"]`, as the Issue's test names them.

## Risks

- Nothing runs live here (Issue 18). The Dock read's `--session` scoping and `--include-bounds` are from `agent-desktop snapshot --help` 1.3.x, not run.
- `apps.reopen("claude")` does not register the new Claude process, so a suite-launched Claude reopened in step 4 is not quit at teardown.
