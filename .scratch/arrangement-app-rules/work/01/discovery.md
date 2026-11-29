# Discovery: Issue 01, saving an arrangement writes the app rules

The map is `work/01/pre-discovery.md`; it was re-read against the code at `main` 61967252 and holds. Only what differs or is added is listed here.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:15` (after `ruledWorkspace`): `appRulesFromDesk(keepingSwitchOf:)`.
- `Sources/KokoCore/Command/CommandResolver.swift:934-985`: `resolveArrangement(_:in:rules:at:)`; the `.save` branch adds `.appRulesChanged`, the `App rules:` line and `wroteSettings`.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:145-157`: `arrangementReply` passes `self.settings.appRules` and calls `takeRuleSettings` on a real run.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:359-361`: the replace alert's detail.
- Tests: new `Tests/KokoCoreTests/AppRulesFromDeskTests.swift`; `CommandResolverTests.swift:2217, 2237` and new save tests next to them; `EngineArrangementTests.swift:45-60, 118, 273, 290` and new tests; `SettingsWindowModelTests.swift:703`.
- Docs: pre-discovery section 7, and `docs/manual-checks.md` checks 16, 17 and a new 18.

## Plan

Pre-discovery section 3, in that order, each step test-first and committed on its own.

## Prior-art tests

Pre-discovery section 6. Core fixtures: `Fixtures.launchedState` on `Fixtures.mainDisplay`, workspaces from `.createWorkspace(name:display:)`, windows moved with `.sendWindow(_:to:)`; an unnumbered workspace appended as `BarSnapshotTests.workspace(_:number:name:in:)` builds it, with an id no other workspace has.

## Risks

Pre-discovery section 8. Added: in `EngineArrangementTests` Terminal's window 11 is in the MacBook's workspace, so every existing save there now also writes a Terminal rule; its HUD and message assertions take the second line `App rules: 1 from the desk`.

## Defaults

Pre-discovery section 9 (D3, D4, D5, D8, D9 taken as written). Alert text: "The desk as it is now replaces what profile <p> saved for this combination, and the app rules become the desk's." (the Issue's example).
