# Issue 08 discovery: a send to another display says so in the HUD

Repeats Issue 06's moved line (`work/06/discovery.md`, "Send: a line ..."), moved from the resolver into the core's send rule, next to the seat line (`explicit-seats` decision 5) it already announces there.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:97-132` (`move`): when the target is shown on a display (`shownOn`) other than the window's own (`window.display`, read before the move), add `.announce("<bundle id> moved to <Display.name ?? key>")` after the restore and before the seat line. `sendFrontWindow` (:26) and `sendWindow` (:51) both go through `move`, so the hotkey and both CLI forms get it. Doc comment of `move` updated.
- `Sources/KokoCore/Command/CommandResolver.swift:173,191,230,257,350-361`: drop `movedLine` and its two uses; the doc comments stop naming it. `displayName` stays (used by `switch`'s refusal, :77).
- Docs: `docs/spec/send-and-hotkeys.md` "Sending to the workspace another display shows" (:163-169) and "Multiple displays" (:254-255); `docs/spec/cli.md` `koko send` (:169), send by key (:223), reply `messages` (:697, the command-layer list loses "send's line"), evidence lines; `skills/koko/SKILL.md:161` (the example line's new text).

## Plan

1. Red: `SendTests` (two displays, arrangement A, the AW named): `sendFrontWindow` and `sendWindow` to the AW's workspace announce "com.apple.Terminal moved to AW2724HF"; to the hidden workspace, and `sendWindow` of a window parked on the AW to the AW's workspace, announce nothing. Green in `move`.
2. Fix the core tests whose exact effects now gain the line (SendTests, OtherDisplayWorkspaceTests, SeatsTests and any other two-display send test the run shows).
3. Resolver: remove `movedLine`; `CommandResolverTests` (:619 `moved`, :1945 "a send to a workspace shown on another display says the window moved there") now expect no resolver line.
4. Engine: `EngineRequestTests` (:910 real and dry run, :947 the seat case) expect the core's text once, after which the seat line; the dry run gets it from the core's announces as the seat line does. `EngineHotkeyTests`: new test, arrangement A named, ⌃⌥⌘⇧2 from the MacBook, the HUD shows "com.apple.Terminal moved to AW2724HF".
5. Docs and SKILL.md. Targeted checks: typecheck + lint; SendTests, OtherDisplayWorkspaceTests, SeatsTests, CommandResolverTests, EngineRequestTests, EngineHotkeyTests, plus every core/Engine test file that asserts send effects on two displays (found by the run).

## Prior art

- The seat line in `move` and its tests (`SendTests."sendWindow during show all parks nothing and still restores on another display"`, `SeatsTests` :744).
- `EngineHotkeyTests."on arrangement A with focus on the AW2724HF, ⌃⌥⌘F1 ..."` for a two-display hotkey Engine; `EngineRequestTests.namedA` for named displays.

## Defaults taken

- App named by bundle id: the state keeps no app name (`ObservedApp.name` lives only in observations), as the seat line does.
- Text is "<bundle id> moved to <display>", per the criterion; Issue 06's "window <key> (<app>) ..." wording goes.
- "Its own display" is `TrackedWindow.display` before the move (Issue 06's rule): a parked window sent to the workspace shown on its last display gets no line. During show all a send to another display's workspace still restores there, so it announces too.
- Since the core announces it, the HUD also shows it for a CLI send (cli.md: core texts reach the HUD); the Issue says "the HUD shows it for the hotkey and the CLI alike".

## Risks

- Other two-display tests asserting exact send effects break; the run lists them. `RandomSequenceTests` checks invariants only.
- Multi-display: core- and Engine-tested on arrangement A only; not hand-checked on two monitors.
