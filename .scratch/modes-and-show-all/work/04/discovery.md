# Issue 04 discovery: replies say which modes ended

The Issue's line refs are stale; current places below.

## Files that change
- `Sources/KokoCore/Command/CommandReply.swift:56-87` `Mutation` gains `ended: [String]`; `CodingKeys` (291), decode (347-355, required key), encode (404-413).
- `Sources/KokoCore/Command/CommandResolver.swift:4-32` `CommandResolution` gains `ended` (the Engine fills it).
- `Sources/KokoPlatform/Engine/Engine+Command.swift:10-43` `commandReply`: the resolve closure captures the Engine's build prompts open before the events and chains a refine that sets `ended` from before/after (after the caller's own refine). `changed` = revision moved || wroteSettings || ended non-empty; `focusOnly` = resolver's isFocusOnly && !changed.
- `Sources/KokoPlatform/Engine/Engine.swift:388-404` `process`: the variant-names rule becomes a static helper shared with the `ended` computation, so both close the variant rename prompt on the same condition.
- Help: `Sources/KokoCore/ReadModel/KokoCommand.swift:237-248` (one paragraph on `ended`); `docs/spec/cli.md:703-705` (reply section; drop "Ending build mode alone keeps changed: false") and every mutation JSON example (`"ended":[]`); `skills/koko/SKILL.md` (read `ended`); `docs/manual-checks.md:406` if it quotes a reply line.
- e2e: `e2e/src/drivers/koko.ts:47-60,150-163` (`ended` typed as the five names), `e2e/src/fixtures/koko-replies.ts` (lines copied from CommandReplyTests, plus a new `endedLine`), `e2e/src/drivers/koko.test.ts` (one test).

## How `ended` is computed (order fixed)
- `showAll`: view was `.showingAll`, is not after. `buildMode`: view was `.building`, is not after.
- `namePrompt`: `state.namePrompt` set before, nil after.
- `templatePrompt`: `isNamingTemplate || renamingTemplate != nil` before, and build mode is off after (the rule `process` applies).
- `variantPrompt`: `isNamingVariant` before and build mode off after; or `renamingVariant` before and (build mode off after, or the build workspace's variant names changed).
- Same function for a real run and a dry run (the dry run's `after` is the copy), so a dry run says what would end.

## Tests (test-first)
- CommandReplyTests: the two literal lines gain `"ended":[]`; a new round trip with `["showAll","buildMode"]` (order kept, not sorted).
- EngineRequestTests (fixture A where display matters): show-all `--off` (and its dry run) → `["showAll"]`, `changed: true`; a switch on the build display with the name prompt open → `["buildMode","namePrompt"]`, real and dry run; template/variant prompt + switch on the build display → `["buildMode","templatePrompt"]` / `["buildMode","variantPrompt"]`; variant rename prompt + `variant-add` → `["variantPrompt"]`; `koko focus` → `ended: []`, `focusOnly: true`, `changed: false` (the `focused` helper).
- LiveCommandSocketTests:297 literal; KokoCommandTests help row; e2e driver test.
- Prior art: explicit-cli Issue 06's `acted` (CommandReplyTests "acted names…", koko.test.ts "a reply's acted is read…", `actedLine` fixture).

## Risks
- Every test that compares a whole mutation reply after a mode ended now sees `changed: true` and a non-empty `ended`; found by running EngineRequestTests and the Engine suites that reply.
- `Mutation.init` takes `ended` with a default `[]` so the many test helpers stay as they are; equality still compares it.

## Defaults taken
- `ended` is required when decoding (the app and the client ship in one bundle, as for `acted`).
- The workspace rename prompt (`renaming`) is not in the list: no command ends it and the Issue does not name it.
- Multi-display: Engine tests on fixture A (arrangement A); not hand-checked on two monitors.
