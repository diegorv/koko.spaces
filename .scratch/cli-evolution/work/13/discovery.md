# Issue 13 discovery: koko seat and koko unseat

Repeats work folder 12's pattern (CLI events next to the variant cases, a resolver on `applyTarget(refusesShowAll: false)` and `variantIndex`, `RandomEvents` draw from `escapes` with counters, `RandomEngineRun` CLI draws). Differences: two events that change seats only, a bundle id and a zone number operand, `no_such_zone` against a named (maybe inactive) variant, and an open-window message.

## Files that change
- Core: `Arrangement.swift:20-26` (`seat(_:in:)`), `WorkspaceState+Seats.swift:7-13` (`seatApp` calls it; new `seat(_:inZone:ofVariant:on:)`, `unseat(_:ofVariant:on:)`, `variantZones(ofWorkspaceAt:variant:)`), `Event.swift:~97` (`seatApp`, `unseatApp` after `removeVariant`), `WorkspaceState+Handle.swift:~133`, `EventLogLine.swift:~110,~125` (exhaustive).
- CLI: `CommandRequest.swift` (`seat(app:zone:variant:display:…)`, `unseat(app:variant:display:…)`; wire `seat`/`unseat`, keys `bundleId`, `zone`, `variant`, `display`), `CommandParser.swift:25-44` (two parsers, reuse `bundleIDProblem`, `wholeNumber`), `CommandResolver.swift` (`resolveSeat`, `resolveUnseat` on `applyTarget(…, refusesShowAll: false)` + `variantIndex`), `Engine+ReadModel.swift:~85` (routes), `KokoCommand.swift` (help).
- Tests: SeatsTests, GatherTests, CommandParserTests, CommandRequestTests, CommandResolverTests, KokoCommandTests (if the help list is asserted), EngineRequestTests, RandomEvents, RandomSequenceTests, RandomEngineRun, EngineRandomSequenceTests (rows).
- Docs: `docs/spec/cli.md` (index rows, section "seat and unseat", exit-2 row if listed), `docs/spec/build-mode-and-templates.md:133,141,143`, `GLOSSARY.md:68`, `skills/koko/SKILL.md`, spec.md Release gate item 8 (`:322`).

## Plan
1. Core test first (SeatsTests, GatherTests cases) -> `Arrangement.seat`, two rule bodies, events, handle, log line.
2. RandomEvents `seatEvent` (~0.02, escapes, after `variantEvent`) + `seatChanges`/`unseatChanges` -> RandomSequenceTests.
3. Request/parser test first -> CommandParserTests, CommandRequestTests.
4. Resolver test first -> CommandResolverTests.
5. Engine routing test first -> EngineRequestTests; RandomEngineRun draws -> EngineRandomSequenceTests.
6. Help, docs, skill, release gate; targeted checks.

## Prior art
- SeatsTests `desk()`, `put`, `observe`; GatherTests `desk(seats:)` and the gather case at `:151`; CommandResolverTests fixture-A variant cases; EngineRequestTests variant-add/delete cases (Issue 12) and EngineVariantsTests `launchedEngine(record:)`/`Record`.

## Risks
- New `escapes` and CLI draws shift every seed; guard counters must stay > 0 (tune only the new draw).
- `seatApp` refactor must keep snap seats byte-identical (SeatsTests, PutInZoneTests guards).

## Defaults taken
- Open points 1-5: the Issue's defaults (inactive-variant line; left-alone window counts; no line for `unseat`; `reseat` unchanged; D6 documented).
- Usage texts follow 11/12: "seat needs a bundle id and a zone number", "seat takes a bundle id and a zone number: …", "seat needs a zone number of 1 or more: <x>", "unseat needs a bundle id", "unseat takes one bundle id: …", the shared bundle-id problem. A blank bundle id on a raw socket request is refused by the resolver ("seat needs a bundle id"), as `rule-set` does.
