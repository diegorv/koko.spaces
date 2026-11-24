# Issue 12 discovery: koko variant-add, variant-rename and variant-delete

Repeats work folder 08's pattern (twin events next to the panel's, a resolver on `applyTarget` and the variant selector, `RandomEvents` draw from `escapes` with counters, `RandomEngineRun` CLI draws). Differences: three events, no settings write of its own, `--yes` on a second command, and the panel's delete alert gains a re-check.

## Files that change
- Core: `WorkspaceState+Variants.swift:150-207` (bodies of `addVariant`/`renameVariant`/`deleteVariant` move to private `…(ofWorkspaceAt:)`; twins `createVariant(named:on:)`, `nameVariant(_:to:on:)`, `removeVariant(_:on:)` look up `desk.shown[display]`; `removeVariant` does nothing for the active one during show all; `isVariant(_:named:ofWorkspace:shownOn:)`). `Event.swift:90-96`, `WorkspaceState+Handle.swift:121-126`, `EventLogLine.swift:106-125` (exhaustive).
- App: `VariantDeleteConfirmation.swift:9-21` (capture the workspace id before `runModal`, send only while `isVariant` holds).
- CLI: `CommandRequest.swift` (`variantAdd(name:display:…)`, `variantRename(variant:name:display:…)`, `variantDelete(variant:display:…)`; wire `variant-add`/`variant-rename`/`variant-delete`, keys `variant`, `name`, `display`), `CommandParser.swift:25-41` (three parsers; `--yes` via `acceptsYes`), `CommandResolver.swift:300-328,462-477` (`applyTarget(_:in:refusesShowAll:)`, `variantIndex(_:in:)` shared with `resolveVariant`; `resolveVariantAdd/Rename/Delete`), `Engine+ReadModel.swift:70-73` (routes), `KokoCommand.swift:15-120` (help).
- Tests: VariantTests, CommandParserTests, CommandRequestTests (wire), CommandResolverTests, KokoCommandTests, EngineRequestTests, RandomEvents, RandomSequenceTests, RandomEngineRun, EngineRandomSequenceTests (rows).
- Docs: `docs/spec/cli.md` (index rows, section, exit-2 row), `docs/spec/build-mode-and-templates.md:118,121,122,127,217`, `skills/koko/SKILL.md`, spec.md Release gate item 8 (`:322`).

## Plan
1. Core twins + `isVariant` test first -> VariantTests (+ BuildModeTests, BuildModePanelModelTests, DisplayChangeTests guards).
2. Alert re-check (app, two lines).
3. RandomEvents draw (~0.03, escapes, any view, random connected display) + counters -> RandomSequenceTests.
4. Request/parser test first -> CommandParserTests, CommandRequestTests, KokoCommandTests.
5. Resolver test first -> CommandResolverTests.
6. Engine routing test first -> EngineRequestTests; RandomEngineRun draws -> EngineRandomSequenceTests.
7. Help, docs, skill, release gate; targeted checks.

## Prior art
- `VariantTests.deskWithStacked()`, `applyVariant in build mode … same state as chooseVariant`; `CommandResolverTests` fixture-A variant cases (`:580-620`); EngineVariantsTests `Record`/`makeEngine`; EngineRequestTests held write + `savingEngine`-style save recording.

## Risks
- New `escapes` and CLI draws shift every seed; guard counters must stay > 0 (tune the new draw only).
- `applyTarget` refuses show all before "shows no workspace"; the new commands must not, so the check becomes a parameter, keeping 08's order.

## Defaults taken
- Event names as the Issue suggests. Usage texts follow 08: missing/extra operands "variant-add takes one name: …", "variant-rename needs a name or a number", "variant-rename takes a variant and a name: …", "variant-delete needs a name or a number", "variant-delete takes one name or number: …"; flags "unknown option for <cmd>: <flag>". After `--`, a name may start with `-`.
- `--yes` does not travel, as for `delete`. Open point 1 (alert re-check): default taken, built.
