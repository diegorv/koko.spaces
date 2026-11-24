# Issue 08 discovery: koko template, koko variant and koko save without build mode

Repeats the request/parser/resolver/routing/help/docs pattern of work folders 04-07 (07 for a new core Event with random branches). Differences: two events, a read (`templates`) with its own reply shape, a settings write (`save`) that is no Event, and the resolver's template list.

## Files that change
- Core: `WorkspaceState+BuildMode.swift:9-22` (`activeZones(on:)`, `activeAccordions(on:)`; the build-display vars call them), `:56-93` (`applyTemplate(_:on:)` = old body, guard drops `buildDisplay`, adds `view != .showingAll`; `chooseTemplate` = build guard + `applyTemplate`). `WorkspaceState+Variants.swift:105-113` (`applyVariant(_:on:)`). `Event.swift:47,65`, `WorkspaceState+Handle.swift:97,111`, `EventLogLine.swift:73-121` (exhaustive `kind`/`isSwitch`).
- CLI: `CommandRequest.swift` (`templates`, `template(name:display:…)`, `variant(selector:display:…)`, `save(name:overwrite:display:…)`; wire `template`/`variant` keys, `overwrite`), `CommandParser.swift:25-46`, `CommandReply.swift` (`Outcome.templates([TemplateEntry])`, `TemplateEntry`/`TemplateZone` Codable), `CommandResolver.swift` (`CommandResolution.wroteSettings`, `resolveTemplate`, `resolveVariant`, `resolveSave` → a `Save` plan), `CommandTransportResult.swift:17`, `KokoCommand.swift` (help, print the templates array pretty+sorted).
- Engine: `Engine+ReadModel.swift:21` (routes; `templates` through `read`), `Engine+Command.swift:35` (`changed || payload.wroteSettings`), `Engine+Templates.swift` (`saveTemplateReply`: the resolver plan, then `settings.saveTemplate`/`overwriteTemplate` + `writeSettings([.templates])` unless dry run).
- Tests: BuildModeTests, VariantTests, CommandResolverTests, CommandParserTests, CommandReplyTests, CommandRequestTests, KokoCommandTests, EngineRequestTests, RandomEvents, RandomSequenceTests, RandomEngineRun, EngineRandomSequenceTests, EventLogLineTests if it lists kinds.
- Docs: `docs/spec/cli.md`, `docs/spec/build-mode-and-templates.md:85,114,214`.

## Plan
1. Core per-display zones + `applyTemplate` + `applyVariant` + events (BuildModeTests/VariantTests first) -> BuildModeTests, VariantTests, SeatsTests, BuildModePanelModelTests, UserTemplatesTests, EventLogLineTests.
2. RandomEvents draw from `escapes` (`applyTemplate` built-in on a random display, `applyVariant` 0...count, any view) next to `variantEvent`; counters `templateApplies`, `variantApplies` -> RandomSequenceTests.
3. Request + parser + reply shapes, test first -> CommandParserTests, CommandRequestTests, CommandReplyTests.
4. Resolver, test first -> CommandResolverTests.
5. Engine routing + save, test first -> EngineRequestTests; RandomEngineRun `template`/`variant`/`save` -> EngineRandomSequenceTests.
6. Client printing + help (KokoCommandTests), docs, targeted checks.

## Prior art
- `BuildModeTests.rightHalfSnapped()` and `placedFromTheExternal()` (fixture A); `VariantTests` two-variant setups; `EngineTemplatesTests.SavedSettings` for recording `saveSettings`; EngineRequestTests held-write pattern (`koko new`).

## Risks
- New `escapes` draws and `sendCommand` draws shift every seed; all guard counters must stay > 0 (move draws, never weaken).
- `save` does its write inside the mutation's `resolve` (the only point after trust/ready/if-rev on the loop); a dry run must skip it.
- Zone-editor drafts (ADR-0012) do not exist in the code yet: nothing to discard.

## Defaults taken
- Resolver gets `templates: [Template]` (and `settings: UserSettings` for save) as plain parameters, no `Context` type until Issue 11 needs more.
- Messages: "No template <name>", "No variant <sel>"; save: "save needs a name" (raw blank), "no zones to save", "template <trimmed name> exists", "a built-in template cannot be overwritten". Save checks display, name, zones, then the name rule. Save is not refused in show all (it moves nothing).
- Variant selector is not trimmed (exact match); template name is trimmed. `templates` with any argument but `--help` is a usage error.
- Usage texts follow 07: "template needs a name", "template takes one name: …", same for variant/save; "save needs a name that is not blank".
