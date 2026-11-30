# Issue 02 discovery: a save keeps the app rules of apps not on the desk

Pre-written on 2026-11-30 against main at 7d2af8c6; line numbers re-checked against 89f1092b (after Issue 01).

Blocked by none. It repeats the pattern of `.scratch/arrangement-app-rules/work/01` (which added `appRulesFromDesk` and the save's rule write); only the merge differs.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:17-38` (`appRulesFromDesk(keepingSwitchOf:)`): becomes a merge. Today it returns only the desk's rules (`numbers` at :26-32, one-number filter at :34, sort at :37), so rules of closed or split apps are dropped. Rewrite the doc comment (:17-24).
- `Sources/KokoCore/Command/CommandResolver.swift:962-970` (`resolveArrangement`, `case .save`): `removed` (:963) is always 0 after the merge; drop it and the `, m removed` tail (:970). Doc comment :934-944 ("replaces `rules`" at :941) says "replaces `rules`". `ruleChange(rules:to:)` (:1057) is unchanged.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:337-338` (`appsNote`) and `:422-424` (`replaceArrangementDetail(profile:)`, "the app rules become the desk's").
- `Sources/KokoPlatform/Engine/Engine+Menu.swift:11-16` (`saveArrangementFromMenu` doc comment, "replacing the app rules with the desk's"). `Engine+Settings.swift:151-176` (`arrangementReply`) already passes `self.settings.appRules` (:161), the right merge base: no change. Nothing in `Sources/KokoSpaces` changes.
- Docs: `docs/spec/cli.md:3`, `:47`, `:709` (`save` bullet), `:718` (Evidence test names); `docs/spec/windows-come-and-go.md:22`, `:43`; `docs/spec/displays.md:39`; `docs/spec/menu-bar-and-login.md:73` and `:110` (Apps note quote, "every arrangement save rewrites them, sorted by workspace number", the replace alert quote); `GLOSSARY.md:76` (**App rule**), `:108` (**Saved arrangement**); `skills/koko/SKILL.md:60`; `docs/manual-checks.md` checks 16 (:541, :560, :561), 17 (:579, :593-594), 18 (:603-631), 20 (:665, "replaces them").

## Plan

1. Core, test first in `Tests/KokoCoreTests/AppRulesFromDeskTests.swift`. Add `slack = BundleID(rawValue: "com.tinyspeck.slackmacgap")`. New test A: `desk([app(601, spotify, [window(41)])], highest: 4, sent: [41: 4])`, current `[spotify→5, slack→3 switch]`, expect `[spotify→4, slack→3 switch]`. New test B: chrome with windows 11, 12 sent to 2 and 3, live window 21 sent to 2; current `[herdr→5, chrome→1 switch]` (herdr not running), expect `[herdr→5, chrome→1 switch, live→2]` (a re-sort by workspace would give chrome, live, herdr, so this pins the kept order and the append). Adapt the two tests below and the suite's doc comment (:4-6, "sorted by workspace then bundle id"). See them fail, then implement: compute the desk's `(app, number)` pairs as today, sort them by (workspace, bundle id), and fold them into `current` with `AppRule.rules(_:setting:to:switch: nil)` (`Settings/AppRule.swift:43-58`), which updates a ruled app in place keeping its `switch` and appends a new one with `switch` false. Rename the label `keepingSwitchOf:` to `mergedInto:` (call sites: `CommandResolver.swift:962`, test lines :69, 82, 94, 103, 114, 132, 145). Commit.
2. Resolver and Engine, tests first: adapt the `CommandResolverTests` and `EngineArrangementTests` tests below, then change `.save`: `newRules = state.appRulesFromDesk(mergedInto: rules)`, message `"App rules: \(n) from the desk"` with `n = state.appRulesFromDesk(mergedInto: []).count` (merging into nothing gives exactly the desk's rules, which the existing `[]` tests pin). Update the doc comments in `CommandResolver.swift` and `Engine+Menu.swift`. Commit.
3. Strings, tests first in `SettingsWindowModelTests`: `appsNote` ends "Saving an arrangement updates the rules of the apps on the desk."; `replaceArrangementDetail` ends "..., and the rules of the apps on the desk are updated." Commit.
4. Docs, glossary, SKILL.md and the manual check (say each amends `.scratch/arrangement-app-rules/spec.md`; leave that folder's files alone, they are history). In check 18: Setup no longer says "replaces them"; add `koko rule-set com.tinyspeck.slackmacgap 3` with Slack quit; after step 1 `koko rules` still lists Slack → 3; add a step moving Spotify's window to another workspace, saving from the menu, and seeing `koko rules` follow it; drop ", <m> removed" (also in checks 16 and 17) and "no Chrome row" unless one was noted. Commit.
5. Checks: `swift build --build-tests && scripts/lint.sh`; `scripts/test-file.sh Tests/KokoCoreTests/AppRulesFromDeskTests.swift`, `.../CommandResolverTests.swift`, `.../SettingsWindowModelTests.swift`, `Tests/KokoPlatformTests/EngineArrangementTests.swift`; then the full suite, as the Issue asks.

## Existing tests that change

- `AppRulesFromDeskTests` :106 `an app whose windows closed has no rule, and its current rule is not kept`: now expects `[chrome→2 switch, spotify→2]`; rename (its rule is kept). :135 `a kept rule keeps its switch ..., a closed app's goes`: expects `[spotify→5 switch, chrome→1 switch, live→4]`; rename. :58, 75, 85, 97, 119 pass `[]` and keep their results.
- `CommandResolverTests` :2279 `koko arrangement save counts the rules of apps with none left as removed, not a moved one`: events `.appRulesChanged([terminal→2 switch, chrome→1, spotify→4, notes→2])`, message `"App rules: 2 from the desk"`; rename. :2296 `... of a desk that gives no rule removes every rule`: no `appRulesChanged`, message `"App rules: 0 from the desk"`, `!wroteSettings`; rename to "keeps every rule". :2263, :2271, :2308 unchanged.
- `EngineArrangementTests` :392 `each save writes the desk's app rules to settings.json ...`: `desk` (:417) becomes `ruledSettings.appRules + [terminal→number]`; in `.menuReplace` the `setAppRule(for: chrome, workspace: 3)` and `count == 2` lines (:408-409) become a no-op, drop them and keep both saves; rename. :466 dry-run message becomes `"App rules: 1 from the desk"`. :126, :283, :305, :511 unchanged.
- `SettingsWindowModelTests` :309 (`appsNote` at :312) and :896 `the saved arrangements texts` (:906).

## Risks and defaults

- Default: the save message keeps `App rules: <n> from the desk`, n counting the desk's rules only; `, <m> removed` goes (it can no longer happen). The Issue is silent here.
- Default: new rules are appended after the current ones, sorted among themselves by (workspace, bundle id), since `members` has no order. `koko rules` and the Apps page now keep settings order instead of being re-sorted at each save.
- Default: a rule of an app whose windows are only in an unnumbered workspace is kept as it is, like a split app's (the Issue names only the split case). An app with no bundle id still gets none.
- Default: the Issue's "add the hand check" is met by extending check 18 (the save-writes-rules check) rather than a new numbered check; same steps either way.
- Not changed: `KokoCommandHelp.swift` (`arrangement` page, :620-648) says nothing about rules; `docs/spec/cli.md:647` ("for every app the desk gives a rule") and `persistence-and-recovery.md:159` ("a save ... that changes the app rules") stay true; `SettingsWindowModel.swift:335-336` (save on quit writes no rule) stays.
- Default: `replaceArrangementDetail` is reworded although the Issue lists only the Apps note, because its text becomes false. Issue 05 carries `appsNote` to the Workspaces page with this wording.
- Kept rules may name a workspace number that no longer exists; `ruledWorkspace` (:8-15) then lets the window join where it opened, as today.
- Not checked by tests: the HUD text and a real app following a kept rule; check 18 is for the owner (the menu and `koko rules` can be driven with `agent-desktop`, real Slack and Spotify launches cannot).
