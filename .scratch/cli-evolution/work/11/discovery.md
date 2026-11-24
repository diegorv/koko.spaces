# Issue 11 discovery: koko rules, rule-set, rule-remove and prefer

Repeats work folder 08's pattern (request/parser/reply/resolver/routing/help/docs; a read like `templates`; a settings write inside the mutation's `resolve` behind `!isDryRun`, like `save`). Differences: the mutations return an existing Event (`appRulesChanged`), no new Event, no `RandomEvents` change.

## Files that change
- `Sources/KokoCore/Settings/AppRule.swift`: `static func rules(_:setting:to:)` (the body of `Engine+Settings.swift:56-63`); `Engine.setAppRule` keeps its guard and calls it.
- `CommandRequest.swift:4-41,78-86`: `rules`, `ruleSet(app:workspace:…)`, `ruleRemove(app:…)`, `prefer(workspace:display:…)` (display nil = `--clear`); wire keys `bundleId`, `workspace`, `display`.
- `CommandParser.swift:25-38,310-356`: `parseRules`, `parseRuleSet`, `parseRuleRemove`, `parsePrefer`; `MutationFlags.acceptsClear`.
- `CommandReply.swift:16-32,204,256-309`: `Outcome.rules(RulesListing)`, `RulesListing { appRules, preferredDisplays: [PreferredDisplay] }`; `CommandTransportResult.swift:17`.
- `CommandResolver.swift`: `resolveRuleSet`, `resolveRuleRemove`, `resolvePrefer`, a `numberedWorkspace` helper next to `workspace(_:in:)` (:423).
- `KokoCommand.swift:15-112,187-208`: help lines + paragraph; print `rules` pretty+sorted.
- `Engine+ReadModel.swift:22-99`: route the four; `Engine+Settings.swift`: `ruleReply` (resolver with `settings.appRules`/`preferredDisplays`, then `takeRuleSettings` unless dry run) and `takeRuleSettings`.
- Tests: CommandParserTests, CommandRequestTests (wire), CommandResolverTests, CommandReplyTests, KokoCommandTests, EngineRequestTests, RandomEngineRun, EngineRandomSequenceTests (guard rows).
- Docs: `docs/spec/cli.md`, `README.md` (row 64 counts), `windows-come-and-go.md:15`, `displays.md:65`, `menu-bar-and-login.md:98`, `skills/koko/SKILL.md`, spec.md Release gate item 8.

## Plan
1. `AppRule.rules` + refactor `setAppRule` → EngineSettingsTests, AppRulesTests stay green.
2. Request, parser, reply shapes test first → CommandParserTests, CommandRequestTests, CommandReplyTests.
3. Resolver test first → CommandResolverTests.
4. Engine routing + settings write test first → EngineRequestTests.
5. Client printing + help → KokoCommandTests.
6. RandomEngineRun CLI input + check → EngineRandomSequenceTests.
7. Docs, skill, release gate; targeted checks.

## Prior art
- `EngineRequestTests` `SavedSettings`/`savingEngine` (settings + fields log), templates read test (untrusted, after finish), `EngineSettingsTests."the next observation uses the rules set…"` setup.
- `CommandResolverTests.desk()`, `connectedKeys`, `displayless`.

## Risks
- `RandomEngineRun.persisted` strips the transient fields the file does not hold, but not `appRules`/`preferredDisplays` (always empty until now). A CLI rule makes `engine.state` differ from the decoded `state.json`, so the run's write checks would fail spuriously: strip both there (test support only; the file never holds them, `WorkspaceState.swift:121-130`).
- New CLI draws shift every seed; guard counters must stay > 0. Rule commands are not counted in `commandChanges` (they change no desk).

## Defaults taken
- Resolver context: plain parameters `rules:` and `preferredDisplays:` (as 08 passed `templates:`), no Context type.
- Usage texts: the Issue's suggestions; extra operands: "<cmd> takes …: <operands>"; `--display`/`--yes` fall to "unknown option for <cmd>". `rules` with anything: "rules takes no arguments: <args>".
- No resolver guard for a blank bundle id from a raw socket line (not in the criteria).
- Owner open points 1 and 2: the Issue's defaults (selector must resolve; `display` null).
