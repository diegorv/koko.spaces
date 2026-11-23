# Issue 18 discovery: a seated app that opens elsewhere goes to its seat

Owner answers 1(a), 2(a), 3(a), 4(a): build "What to build" as written. Repeats the ruled-newcomer path of Issue 03 (`work/03`); only the routing source differs (a seat instead of a rule).

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Seats.swift`: new `seatingWorkspace(of:_:openedOn:) -> Int?` after `seatedZone` (`:46-49`).
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:287-296` (newcomer loop in `apply`): after `ruledWorkspace`, when `isSettled && seatsNewcomers`, ask `seatingWorkspace`; on a hit, `joinWorkspace(at:on:_:of:)` and append to `ruled`. Doc of `apply` names it.
- `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:17-39`: doc of `followAppRules` names the seat-moved newcomer. No code change.
- Tests: `SeatsTests` (fixture-A move both directions, button down, guard already-present, two windows, seated both places, hidden only, build/prompt/show-all/arrangement-B first scan/left alone, relaunch and first launch), `AppRulesTests` (rule wins, two args), `CrossingDisplaysTests` (crossing stays free), `EngineEveryDisplayTests` (arrangement A), `RandomSequenceTests` counter `seatsOnTheOtherDisplay` (+ a draw in `RandomEvents` only if a seed never hits it).
- Docs: `docs/spec/windows-come-and-go.md`, `build-mode-and-templates.md`, `displays.md`, `switching-and-show-all.md`, `docs/decisions/ux-decisions.md` (UX-16), `GLOSSARY.md` (Seat, App rule).

## Plan

1. Red: first SeatsTests criterion (both args) and the button-down one. Then `seatingWorkspace` + the `apply` branch. Green.
2. Two-window test (passes by asking inside the loop after earlier joins).
3. Guards (should pass): already present, seated both places, hidden only, no-move cases, relaunch/first launch, AppRules rule wins, crossing stays free.
4. Engine test on arrangement A.
5. Random counter; add a draw only if a seed reads 0.
6. Docs.

`seatingWorkspace` guards: `desk.view == .normal`, `namePrompt == nil`, bundle id not empty, `!candidate.isLeftAlone`, no rule for the app in `appRules` (any number), `seatedZone` nil for the workspace shown on `display`; candidates are workspaces shown on another display (first in `workspaces` order) with a `seatedZone` and no member of the app.

## Prior art

- `AppRulesTests."a ruled window opening on the MacBook moves to the AW2724HF that shows its workspace and takes the keyboard"` (effects shape restore + focus, `desk` unchanged).
- `SeatsTests."on fixture A a new window opening on the AW2724HF seats in the AW's workspace ..."` (zone frames: MacBook left `0,33,735,857`, AW right `718,-1050,960,1050`).
- `EngineEveryDisplayTests."on arrangement A a seated app's new window on the AW2724HF is restored to its zone ..."`.

## Risks

- `followAppRules` for the decider on another display relies on `switchDesk` restoring it into the zone; the Issue says the rule path already does this. If `switchDesk` puts a restore not equal to the zone frame, the first test catches it.
- A seat-moved newcomer and a ruled one in one observation: last decides (Issue default), no extra code.
- The random counter may need a new draw; seeds are never changed.

## Defaults taken

The Issue's "Defaults taken" list, as written (active variant only, left-alone never moved, first candidate in `workspaces` order, restored once with no seat rewrite, only the first window of an app in one observation moves, last newcomer decides focus).
