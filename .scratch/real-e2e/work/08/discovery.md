# 08 discovery: build-01, day-01 and the shared desks

Builds on `work/01/` (DSL, runner, lint, `--list`), `work/02/` (session, seed, FakeMac), `work/03/` (koko driver, oracles), `work/05/` (apps, desktop, registry, `makeDrivers`) and Issue 07's `e2e/probed.md`.

## Files that change (under `e2e/`)

- New `src/oracles/ui.ts` + `ui.test.ts`: `promptTop`, `panelTop`, `placementMisses`, `statusLabel` (copied from `StatusMenuModel.label(for:)`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:159-180`), `menuRow` (:226), `hudLine` (`WorkspaceState+Observed.swift:639-642`).
- New `scenarios/fixtures.ts`: `HALVES`, `FULL`, `SEED_TEMPLATES`, roles, desk facts, `fresh`, `morning`, and the step kit the two scenarios share (ports, `V`/`Z`/`A`, probe facts read from `probed.md`, focus polls).
- New `scenarios/build/build-01-…scenario.ts`, `scenarios/day/day-01-…scenario.ts`.
- New `src/scenarios-test/{fakes.ts,fixtures.test.ts,scenario-list.test.ts,testdata/state-fresh.json,testdata/state-morning.json}`. `fakes.ts`: a fake koko desk on FakeMac behind the real koko driver and guard (so argv is the real driver's), a fake `kh`, a fake apps driver, FakeMac's FakeClock.
- `src/safety/seed.ts:16-27`: `defaultSeedTemplates` moves to `SEED_TEMPLATES`; `templates` becomes required. `src/safety/session.ts:30-38,104,114-121`: `seedTemplates` required; `freshStart({ launch })` (the "no launch" option), `launch()` and `seeded()` on `SafetyPort`.
- `src/run.ts:194` passes `seedTemplates: SEED_TEMPLATES`; `:300` adds `kh`, `apps`, `desktop`, `events` to the ports. `src/drivers/wire.ts` and `src/oracles/events.ts` declare those ports.
- `src/drivers/desktop.ts`: `statusLabels()`, the status item's AX label (c9), same snapshot as `menu()`.
- Tests that name the moved list or the `--list` output: `seed.test.ts`, `session.test.ts`, `harness-01.test.ts`, `session-harness.ts`, `run.test.ts:69` (four lines now).

## Plan (test first, one commit each)

1. ui.ts → `ui.test.ts` 4 cases.
2. Seed move + fresh start without launch → seed/session tests.
3. Ports, desktop label → desktop.test.
4. fixtures.ts + fakes + testdata → `fixtures.test.ts` 4 cases.
5. build-01, day-01 → `scenario-list.test.ts` 3 cases + a static scan (no Return/Esc post, no Herdr focus/activate, no `open -a`), lint, `--list`.

## Defaults taken (beyond the Issue's own list)

- `koko template` is workspace-scoped since explicit-cli Issue 07 (`drivers/koko.ts:122`, the driver refuses `--display` on it), so `morning.build` sends `template "e2e Dev ↕" --workspace 3`. The fixture test checks `--display` on `new` and `--workspace` on `template`.
- P06: the status item is off every display and "Rename…" was not reached, so day-01 step 1 falls back to `koko rename 1 Ai` and c1 is CHECK "rename prompt not exercised (P06)". The AXPress path is not built: the desktop driver has no status-menu press, and P06 shows it cannot reach "Rename…" on this Mac; with P06 reached the step still renames by CLI and c1 says why.
- P07: no GitHub Desktop or Chrome grab point, so steps 7 and 18 take the ⌃⌥⌘F2 fallback with its CHECK; step 21 tries `edge:left` and, without a point, is CHECK.
- c4's "system-wide focused element" is read as koko's own app focus (`kh windows focused --pid`, Issue 23); P13 found the system-wide read empty, which is recorded as a fact.
- Roles bind by bundle id (and title for `vscode`, `chromeA`) in live `koko state`, joined to `kh` by `windowID`; the registry is not read.
- Claude: when a Claude process runs, its window is bound; otherwise `apps.launch("claude")`. VS Code windows come from `apps.newWindow("vscode", "koko-e2e-dev")`.
- "Delete Workspace submenu disabled" is judged as no Delete rows in the menu snapshot (agent-desktop gives no enabled flag).

## Found while building

- `.gitignore`'s `build/` caught `e2e/scenarios/build/`; that folder is re-included.
- build-01 starts from `nothing()`, which made the session skip the backup when it runs alone, and its fresh start would have quit the owner's koko. `needs.backup` (`dsl/scenario.ts`) makes the session back up and seed; the port's `freshStart` refuses with no backup held.
- Both zone pickers have a "↕" segment (P04), so `desktop.press(name, within, group)` scopes to "Zone 2".
- c9's `handledBy` also accepts `putFrontWindowInZone 2`, the line of the ⌃⌥⌘F2 fallback P07 forces.
- c11 (seed-kept) is literal: any key koko adds besides `variants` fails. koko's encoder writes every key it knows (`UserSettings+Codable.swift:55-70`), so this may fail live; Issue 09 decides.
- build01.c12 without P05: the step posts nothing, so the runner's handledBy wait gives CHECK, not the INFO the Issue names.

## Risks

- Nothing here runs live; Issue 09 does. Step bodies follow the probed facts, but AX/HUD timing may need fixes there.
- day-01 is long (24 steps); a judge that throws is FAIL, so every judge reads with explicit caps.
