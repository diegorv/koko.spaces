# 05: `koko state` gives workspace and zone numbers and whether a window is parked

**What to build:** Three fields of `koko state` made a client guess on 2026-11-27:

- `displays[].activeWorkspace` is a workspace id. The key does not say so, and after `renumber` the agent read it as the number.
- `windows[].zone` is a zone id, and zone ids change on every `template` and `variant`.
- Nothing says whether a window is parked. `windows[].display` is "shown on, or last shown on while parked" (`TrackedWindow.swift:9-12`), so windows sent into a hidden workspace still read the Dell.

With this Issue, `koko state` (schema 7) adds:

- `displays[].activeWorkspaceNumber` (the number, or `null` for an unnumbered workspace or none)
- `windows[].zoneNumber`
- `windows[].visibility` (`"shown"` or `"parked"`)

Existing keys keep their meaning, so readers of `activeWorkspace` keep working.

**Files:** Sources/KokoCore/ReadModel/ReadModel.swift (Display `:21-49`, `:282`; Window `:52-…`, `:292-302`; `currentSchemaVersion`), Tests/KokoCoreTests/ReadModelTests.swift (exact-JSON blocks near `:113, :131, :153, :383, :493, :511, :533, :677, :699`), Tests/KokoCoreTests/CommandReplyTests.swift (`:24`, if it pins the version), docs/spec/koko-state.md (`:13` history, `:21`, `:24`, `:61`, Fixed values), docs/spec/cli.md (`:127`), skills/koko/SKILL.md, the `state` help page in KokoCommandHelp.swift, e2e/src/oracles/state.ts (`parseState` accepts only 6 at `:128, :142-143`), e2e/src/oracles/state.test.ts, e2e/src/fixtures/koko-state.ts (verbatim copies of the `ReadModelTests` JSON), e2e/src/scenarios-test/testdata/state-*.json

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- `visibility` comes from `TrackedWindow.visibility` (`Visibility.swift:3-6`): `.parked` gives `"parked"`, and anything else gives `"shown"`. It is koko's belief, not a fresh frame read: a restore that failed leaves a window of a shown workspace at its park point (`docs/spec/parking-and-rescue.md`, "What you see when a restore fails"). Say so in the spec and the skill.
- `zoneNumber` is the number of the zone with that id in the workspace's current layout, or `null` with no zone.
- The revision key (`ReadModel.swift:334-341`) includes the new fields. All three derive from what is already in the key, so the revision moves no more often than today. Check this with the test below.
- The e2e harness lands in the same change. `parseState` would otherwise reject the new app (it checks `schemaVersion === 6`). `obj()` ignores extra keys (`state.ts:77-87`), so only the version check, the types and the copied fixtures change. `fixtures.test.ts` checks that the Swift test still holds the copied text.
- Skill: replace Issue 01's id and parked notes with the new fields. "Use `activeWorkspaceNumber`; a window is on screen when its `visibility` is `shown`."
- `windows[].frame` and `parkedAt` were considered and left out: frames would bump the revision on every drag unless blanked in the key. They can come later.

- [ ] Test first, in `ReadModelTests`: "each display gives the number of the workspace it shows next to its id". Use the existing fixture, whose side display shows id 3 = number 2, so `"activeWorkspace":3,"activeWorkspaceNumber":2`. Add a case where the side display shows the unnumbered "Overflow" workspace: `"activeWorkspaceNumber":null`.
- [ ] Test first: a window in a zone has its `zoneNumber`. A free window has `null`.
- [ ] Test first: a hidden workspace's window encodes `"visibility":"parked"` and a shown one `"shown"`. A send into a hidden workspace gives `"parked"`.
- [ ] Test first: two states that differ only in what the new fields derive from give the same revision key as before the change. The revision moves no more often.
- [ ] `schemaVersion` is 7 everywhere. Every exact-JSON block, the e2e fixtures and the testdata are updated in the same change, and the Comments list them.
- [ ] `cd e2e && bun test && bun run typecheck` pass.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (id-vs-number and hidden-window analyses).
