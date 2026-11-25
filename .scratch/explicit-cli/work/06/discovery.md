# Issue 06 discovery: every reply names what it acted on

## Files that change

- `Sources/KokoCore/Command/CommandReply.swift`: `Mutation` (:55-82) gains `acted: Acted`; new `Acted {workspace?, window?, variant?}` (synthesized Codable: absent keys, `{}` when empty), `Window {key, app}`, `Variant {number, name}`; `CodingKeys` (:240) gains `acted`; decode (:289) reads it as required, encode (:345) writes it. `Workspace` (:85) gets an explicit `encode` writing `number` as `null`, so an unnumbered workspace keeps the documented `{"id","name","number"}` shape (the e2e reader already reads `number: nullable(num)`).
- `Sources/KokoCore/Command/CommandResolver.swift`: `CommandResolution` (:4) gains `acted` (default empty). Each resolver fills it from the state it read: switch :80, move-workspace :119, swap :150, send front :174, zone front :189, send --window :222, zone --window :245, focus :264, rename :322, delete :350, template :403, variant :426, variant-add :451 (number `count + 1`, the trimmed name, as `addVariant` stores it), variant-rename :477, variant-delete :504, seat :544, unseat :562. `Save` (:617) gains `workspace` for `koko save`. Send: a line `window <key> (<app>) moved to <display name>` when the target workspace is shown on a display other than the window's own (`TrackedWindow.display`) and the send has events.
- `Sources/KokoPlatform/Engine/Engine+Command.swift:35`: pass `acted` into the reply. `Engine+ReadModel.swift:84`: `new`'s `refine` also sets `acted.workspace`. `Engine+Templates.swift:38`: save's resolution carries `acted.workspace`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift` help: one paragraph on `acted`.
- `docs/spec/cli.md`: reply section (:638-658) and each command's reply line; `docs/spec/koko-state.md` does not describe mutation replies (only `koko state`), so it is unchanged. `skills/koko/SKILL.md`: step 4/5 (read `acted` to confirm the target) and the worked example (:121-).
- `e2e/src/drivers/koko.ts:44-56, 136-148`: `Reply.acted` type and an `obj(...)` read; one test in `koko.test.ts`; `e2e/src/fixtures/koko-replies.ts:29` gains `"acted":{}`.
- Tests: `CommandReplyTests` (round trip with all three keys, `{}`, number null), `CommandResolverTests` (one test per command group; existing helpers gain an `acted:` argument), `EngineRequestTests` (send's moved line, real and dry run; `new` and `save` acted; expected replies gain `acted`), `KokoCommandTests:565`, `LiveCommandSocketTests:297` (literal line gains `"acted":{}`).

## Plan

1. Red/green `CommandReply.Acted` + `Mutation.acted` with CommandReplyTests; update the reply's constructors.
2. Red/green `CommandResolution.acted` per command in CommandResolverTests; the send moved line.
3. Engine wiring: new/save acted, EngineRequestTests for send's line (real and dry run) and new/save.
4. Help, docs, SKILL.md; e2e driver read + test.
5. Targeted checks: typecheck + lint; CommandReplyTests, CommandResolverTests, EngineRequestTests, KokoCommandTests, LiveCommandSocketTests, EngineTemplatesTests/EngineVariantsTests if they assert replies; e2e `bun test src/drivers/koko.test.ts` and `bun run typecheck`.

## Prior art

- `move-workspace`'s `refine` in `Engine+ReadModel.swift:29-37` (what is known only after the events).
- `CommandReplyTests."a mutation reply encodes every key, null included, as one sorted line"`.
- `EngineRequestTests.movedTwoToTheMacBook` (a reply with a message line, real and dry run) and `swapEngine` (two named displays, for the moved-to line).

## Defaults taken

- "From the state the resolver read": `rename`'s and `variant-rename`'s acted names are the names before the change; `delete` and `variant-delete` name what was deleted. Only `new` (created workspace) uses the state after.
- `template` names no variant (not a variant command). `focus` names only the window.
- The moved line compares the target's display with the window's own display, so a parked window sent to a workspace shown on its last display gets no line. Only the reply says it; the HUD is not changed (the Issue's criteria name `messages` only).
- `Workspace.number` written as `null` also in the created `workspace` field when the created workspace has none (all nine numbers taken); before, the key was missing.
