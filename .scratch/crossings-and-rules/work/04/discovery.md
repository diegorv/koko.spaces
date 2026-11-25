# Issue 04 discovery: a ruled app's new window joins without switching

## Files that change

- `Sources/KokoCore/Settings/AppRule.swift:4-50`: `` `switch`: Bool `` (init default false), own `Codable` so a missing key reads false and false is not written; `rules(_:setting:to:switch:)` takes `switch: Bool?`, nil keeping the app's flag (false for a new rule); `renumbered` keeps the flag.
- `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:40-75` (`followAppRules`): takes `[(window, app)]` for the HUD names. The decider is the last ruled window not left alone whose rule has `switch`; with one, today's code runs unchanged (its switch re-asserts every display, which parks or restores the other ruled windows). With none, and a ruled window not left alone, `reassertEveryDisplay()` puts them in place: the path today's switch takes when the target already shows the workspace (`switchDesk` → `reassertEveryDisplay`), without the focus and the `focusedDisplay` change. The seat loop (:51-65) already names the display that shows the workspace, else the window's own. Then one `.announce` per non-switch ruled window not left alone: "<app> opened in <workspace name>", plus " (hidden)" when no display shows it. Nil focus without a decider.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:313-330` (`apply`): collect `(key, newcomer.app)`.
- CLI: `CommandRequest.swift:65,238,391` (`ruleSet` gains `switches`, wire key `switch` only when true, as `gather`); `CommandParser.swift:453-473` (`--switch`, an `acceptsSwitch` flag in `MutationFlags` :725-790); `CommandResolver.swift:831-850` (`resolveRuleSet(…switch:)`); `Engine+ReadModel.swift:130`; help in `KokoCommand.swift:40,229`. `koko rules` prints `AppRule`'s own encoding (`RulesListing`), so `"switch": true` shows with no change there.
- Settings: `SettingsWindowModel.swift:78-89,221` (`AppRuleItem.switch`), `SettingsWindowView.swift:205-240` (a "Switch to its workspace" toggle), `Engine+Settings.swift:53` (`setAppRule(for:workspace:switch:)`, nil keeping it).
- Docs: `docs/spec/windows-come-and-go.md:15-32,49,171`, ADR-0011, `docs/spec/cli.md:37,579-633`, `skills/koko/SKILL.md:51`, help.

## Plan

1. Red/green `AppRule` codec (`SettingsCodecTests`/`UserSettingsTests` pattern): `{"app","workspace","switch":true}` reads true, missing reads false, false writes no key; `rules(…switch:)`, `renumbered` keep it.
2. Red/green core in `AppRulesTests`: the switch-pinning tests get `switch: true` rules (they become the "today's behavior" tests); new non-switch tests per case: hidden → parked, `desk`/`focusedDisplay` unchanged, no focus, announce "(hidden)"; shown on the other display → restored there, announce; seated → zone then park/restore; preferred display ignored; mixed switch + non-switch in one scan.
3. CLI parser/request/resolver/Engine tests, then the Settings model and toggle, then docs.

## Prior-art tests

`AppRulesTests` (all of it), `SeatsTests` announce lines (:884, :912), `CommandParserTests`/`CommandRequestTests` for `variant --gather` (a bool flag written only when set), `EngineRequestTests."rule-set writes the app rules once…"`, `EngineSettingsTests`, `SettingsWindowModelTests`.

## Risks

- macOS makes the new window key; the scan's follow-up `activated` of a window that scan parked is dropped by `Engine.isReadBeforeKokoParked`, so no branch-4 switch. Not hand-checked; a later ⌘Tab to it still switches (activate branch 4), as for any parked window.
- `reassertEveryDisplay` re-asserts every display, not only the new windows; in a settled scan only the ruled newcomers are out of place, as on today's "shown elsewhere" path.
- Multi-display: core tests on fixture A only; not hand-checked on two monitors.

## Defaults taken

- `rule-set` without `--switch` sets the flag false (the command names the whole rule); the Apps page's workspace picker keeps the flag.
- A left-alone ruled window gets no announce and no move (today: no effect); its comeback still shows its workspace (left out by the spec).
- The announce has no display name, as the Issue writes it; it comes after the rule's moves.
- Tests changed because the decision changed are listed in the Issue's Comments.
