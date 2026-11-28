# Issue 06 discovery: the active profile and "Save arrangement" in the status menu

Same shape as `work/05` (model projection + view + Engine method on the `koko arrangement` path + docs + manual check). What differs: the model is `StatusMenuModel` (the sibling of `SettingsWindowModel`), the Engine method announces its outcome on the HUD instead of returning the refusal, and there is no confirmation (the title says "Replace").

## Files that change

- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:49-97` (`Item`): three new cases, `.activeProfile(title:)` (a disabled line), `.saveArrangement(title:isEnabled:)` and `.profiles`; all carry no event (`action` nil, `:86-96`). `init` (`:199-246`) adds them after Show All Windows, before the unavailable hotkeys row, reading `state.activeProfile`, `state.combination` and `state.savedArrangement`. New title constants beside `:100-114`.
- `Sources/KokoPlatform/Engine/Engine+Menu.swift`: `saveArrangementFromMenu() async`: `arrangementReply(.save)` (the path `changeArrangement(.save)` takes), then `hud.announce` with the reply's message ("Saved the arrangement of ...") or the refusal's.
- `Sources/KokoSpaces/StatusMenu.swift:23-91`: the three rows; Save is `Task { await engine.saveArrangementFromMenu() }`, "Profiles…" is `openSettings(.profiles)` (as `.unavailableHotkeys` opens `.hotkeys`, `:75-79`); `isWarning` lists the new cases.
- Tests: `Tests/KokoCoreTests/StatusMenuModelTests.swift` (the three states; the exact `items` lists at `:89`, `:107`, `:152`, `:196`, `:204`, `:366`, `:386` gain the three items); `Tests/KokoPlatformTests/EngineArrangementTests.swift` (menu save writes what `changeArrangement(.save)` writes and announces; no active profile announces the CLI's refusal; `launchedEngine` takes a `hud`).
- Docs: `docs/spec/menu-bar-and-login.md` ("The action items, in order" and the Settings… paragraph: Profiles… opens Profiles), `docs/manual-checks.md` new check 17.

## Plan

1. Model tests (red) -> `StatusMenuModel` items; update the exact lists. 2. Engine test (red) -> `saveArrangementFromMenu`. 3. View. 4. Docs, manual check 17. 5. Targeted checks.

## Prior art

- `hotkeys that failed to register show as one row counting them, after Show all windows` (exact items list) in `StatusMenuModelTests`.
- `the window's Save writes to state.json what koko arrangement save writes, and its Remove forgets it` and `with no active profile the window's Save is refused with the CLI's text` in `EngineArrangementTests`; `FakeHUD.announcements` as in `EngineProfilesTests:147-157`.

## Defaults taken and risks

- Titles in title case, as every other menu item ("Item titles are in title case"): "Save Arrangement", "Replace Saved Arrangement", "Profiles…". The profile line is exactly `Profile: pessoal (built-in,externo 01)` / `No active profile`.
- Order: after Show All Windows, behind a separator: the profile line, Save, Profiles…; then the unavailable hotkeys row and Settings… as before.
- Save is disabled only with no active profile (not while untrusted): it moves no window; any other refusal (an empty desk, the trust check of `commandReply`) is announced with the CLI's text, lowercase as the CLI prints it after `koko: `.
- The menu redraws from `engine.state` each time it opens, so the line follows a display change or a `koko profile use`.
