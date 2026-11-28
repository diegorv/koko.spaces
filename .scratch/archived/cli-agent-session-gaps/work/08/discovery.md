# Discovery: Issue 08, an if-revision that saw the same desk is accepted

Read: the Issue, `spec.md`, `GLOSSARY.md` (Revision, Read model), `docs/spec/cli.md` (`--dry-run and --if-rev`, the reply, error codes), the skill. No conflict between the criteria: the build goes on.

## Files that change

- `Sources/KokoPlatform/Engine/Engine.swift:145-150`: a `recentRevisionKeys: [Int: ReadModel]` table next to `revisionCounter`, seeded with counter 0's key. `answer` (`:504-506`) asks the table instead of `ifRevision != revision`.
- `Sources/KokoPlatform/Engine/Engine+Revision.swift:11-16`: `bumpRevisionIfChanged` records the new counter's key and drops the one 32 back; a `revisionConflict(for:)` check: accepted when a recorded counter's token (`"<pid>:<n>"`, built, not parsed) equals the one given and its key equals `lastRevisionKey`.
- `Sources/KokoPlatform/Engine/EngineRequest.swift:58-59`: `revisionConflict(current:changed:)`, `changed` nil when the token is unknown.
- `Sources/KokoPlatform/Engine/Engine+Command.swift:81-83`: the failure carries the conflict.
- `Sources/KokoCore/ReadModel/ReadModel.swift:362-374`: `changedParts(since:)` beside `revisionKey`, the coarse list from two keys.
- `Sources/KokoCore/Command/CommandReply.swift:35, 386, 422-425`: `case failure(Failure, revision:, conflict:)`, a top-level `conflict` object `{"changed":[…]|null}`, encoded only when present; `KokoCommand.swift:116-119`, `CommandTransportResult.swift:18`, `CommandLogLine.swift:209, 228` follow the new arity.
- Docs: `GLOSSARY.md:279-281`, `docs/spec/cli.md` (`--dry-run and --if-rev`, reply section), `KokoCommandHelp.swift:584-587` (protocol page), `skills/koko/SKILL.md:29, 104, 135`.

## Plan

1. ReadModelTests: key of A equals key of A after B (side display: Empty → Overflow → Empty with core events); `changedParts` names displays and per-workspace windows / zones / names, and the workspace list.
2. EngineRequestTests: hide Terminal and show it again (`isAppHidden` observations), then a mutation with the first revision succeeds; a differing desk is refused with `changed`; another pid's token and one older than 32 changes are refused with `changed: nil`. Update the two existing stale-revision tests to the new refusal shape.
3. CommandReplyTests: the conflict encodes and decodes.
4. Implement, then docs, skill and help.

## Defaults taken (open questions)

- Labels: `"displays"`, `"showingAll"`, `"ready"`, `"workspaces"` (one created, deleted or reordered), `"workspace:id:<id>"` (its number, name or preferred display), `"workspace:id:<id>.windows"`, `.zones`, `.variants`. The workspace is named by its `id`, in the `id:<n>` selector form, since a number can be absent or renumbered between the two keys, and Issue 05 showed agents mistake a bare id for a number.
- An unknown token (another pid, malformed, or older than the table) replies `conflict.changed: null`: koko cannot tell what changed, so the skill says read `koko state` and plan again. An empty list is never sent on a conflict.
- The message stays "the desk changed: its revision is now …".
- The command log line is left as it is (not a criterion).

## Risks

- A token for a desk A → B → A now passes though focus or titles moved; already not guarded, and stated in the glossary and `cli.md`.
- The e2e driver retries a conflict once; the extra `conflict` key is not read there, so no e2e change.
