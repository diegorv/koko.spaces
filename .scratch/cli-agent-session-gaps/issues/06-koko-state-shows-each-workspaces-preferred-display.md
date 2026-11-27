# 06: `koko state` shows each workspace's preferred display

Merged into Issue 05 on 2026-11-27: the preferred display lands in the same schema 7 bump.

**What to build:** Preferred displays exist only in `koko rules`. They are not in `koko state` and not in the revision, so `--if-rev` does not guard what a `move-workspace` will put on the display it leaves (`docs/spec/cli.md:128`, ADR-0014). On 2026-11-27 the agent had to read `koko rules` separately to check the owner's "2, 3 and 5 on the Dell". With this Issue, each workspace in `koko state` gives `preferredDisplay` (a display key or `null`), and it is part of the revision.

**Files:** Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/Workspace/WorkspaceState.swift, Tests/KokoCoreTests/ReadModelTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/koko-state.md, docs/spec/cli.md, GLOSSARY.md, skills/koko/SKILL.md, e2e/src/oracles/state.ts

**Blocked by:** 05

**Status:** wontfix

**Notes:**

- Blocked by: 05 (same schema bump: land in 7 if both are ready together, else bump to 8).
- Preferred displays live in `settings.json` (`UserSettings.swift:29-31`). The core keeps a copy, which is not written to `state.json` and is reset at relaunch from settings (`WorkspaceState+Relaunch.swift:59`).
- With the field in the revision key, `prefer` then moves the revision and replies `changed: true` with a new revision. `cli.md:630` and the skill line "A rule command answers `changed: true` without moving the revision" change for `prefer`. App rules (`rule-set`, `rule-remove`) stay out of the revision unless the owner says otherwise.
- Skill: "A workspace's preferred display is `workspaces[].preferredDisplay`; `--if-rev` guards it."

**Owner decisions, 2026-11-27:**

- `preferredDisplay` is in `koko state` and in the revision. In an offline read it comes from `settings.json`.
- App rules stay out of the revision.

**Questions that were asked:**

1. Offline (`source: "file"`), should `preferredDisplay` be read from `settings.json`, or be `null` there?
2. Should app rules join the revision too, so that every rule command moves it?

- [ ] Test first, in `ReadModelTests`: "a workspace's preferred display is in the model and in the revision key".
- [ ] Test first, in `EngineRequestTests`: "prefer moves the revision; a move with the if-revision from before the prefer is refused".
- [ ] Specs, glossary and skill updated, including `cli.md:630`.
- [ ] `cd e2e && bun test && bun run typecheck` pass.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (ownership analysis).
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `ready-for-agent`.
- 2026-11-27: Merged into Issue 05 on 2026-11-27: the preferred display lands in the same schema 7 bump.
