# 08: An if-revision that saw the same desk is accepted

**What to build:** The revision is `"<pid>:<counter>"`. The counter moves once per loop step in which the revision key changes (`Engine+Revision.swift:7-16`, `Engine.swift:143-148`, `:389`), and `--if-rev` is a plain string compare (`Engine.swift:496`). So a desk that changes and changes back (A → B → A) refuses an `--if-rev` that saw A, though the read model is the same. Examples: the owner switching 2 → 3 → 2, an app hidden and shown, a dialog opening and closing, a minimize and restore. On 2026-11-27, `koko new --if-rev 54837:10` was refused at `:12` while the owner was switching back and forth.

With this Issue, `--if-rev` is refused only when the desk the token named differs from the desk now. A `revision_conflict` reply also says, coarsely, what changed.

**Files:** Sources/KokoPlatform/Engine/Engine+Revision.swift, Sources/KokoPlatform/Engine/Engine.swift (`:496`), Sources/KokoCore/Command/CommandReply.swift (the conflict error), Tests/KokoPlatformTests/EngineRequestTests.swift (MARK If-revision), Tests/KokoCoreTests/ReadModelTests.swift, docs/spec/cli.md (`:251`, `:292`), GLOSSARY.md ("Revision"), skills/koko/SKILL.md (`:26`)

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Keep the counter: tokens stay readable and monotonic. `bumpRevisionIfChanged` records a bounded map from counter to revision key (the last 32 entries). The check accepts a token when its pid matches and its recorded key equals the current key. It refuses when the pid differs, when the token is unknown or has dropped out of the table, or when the keys differ. The reply still carries the current revision.
- An alternative, a hash of the key as the token, fixes the same case with no table. It loses monotonic numbers and costs an encode and a hash per step. Not chosen.
- `conflict.changed` in the `revision_conflict` reply is a coarse list worked out from the two keys, for example `["displays", "workspace:3.windows", "workspace:3.zones"]`. It holds no titles or names, so it is also safe to log (Issue 03).
- Meaning change, to state in the glossary and `cli.md`: an accepted token now means "the same desk", not "nothing happened in between". Focus was never guarded anyway (`KokoCommandHelp.swift:546`).
- Skill: "On `revision_conflict`, read `conflict.changed`. When it names nothing your plan uses, retry with the new revision. Otherwise read `koko state` and plan again."

- [ ] Test first, in `EngineRequestTests`: "a change undone before the request keeps an if-revision that saw the same desk". Hide the app and show it again, then a mutation with the first revision succeeds (today it gets `revision_conflict`).
- [ ] Test first: a token whose desk differs is still refused, with `conflict.changed` naming the part that changed.
- [ ] Test first: a token from another pid, and a token older than the table, are refused.
- [ ] Test first, in `ReadModelTests`: the revision key of A equals the key of A after B.
- [ ] Glossary, `cli.md` and the skill updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (revision analysis). The session's jumps (10 → 12, 16 → 22, 24 → 38, 54 → 60 → 66) fit A → B → A, but the analysis inferred that from the deltas: the log did not confirm it.
