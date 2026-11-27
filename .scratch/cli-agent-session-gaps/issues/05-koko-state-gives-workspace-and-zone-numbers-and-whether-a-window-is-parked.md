# 05: `koko state` gives workspace and zone numbers, whether a window is parked, and each workspace's preferred display

**What to build:** Four gaps in `koko state` made a client guess on 2026-11-27:

- `displays[].activeWorkspace` is a workspace id. The key does not say so, and after `renumber` the agent read it as the number.
- `windows[].zone` is a zone id, and zone ids change on every `template` and `variant`.
- Nothing says whether a window is parked. `windows[].display` is "shown on, or last shown on while parked" (`TrackedWindow.swift:9-12`), so windows sent into a hidden workspace still read the Dell.
- Preferred displays exist only in `koko rules`. They are not in `koko state` and not in the revision, so `--if-rev` does not guard what a `move-workspace` will put on the display it leaves (`docs/spec/cli.md:128`, ADR-0014). The agent had to read `koko rules` separately to check the owner's "2, 3 and 5 on the Dell".

With this Issue, `koko state` (schema 7) adds:

- `displays[].activeWorkspaceNumber` (the number, or `null` for an unnumbered workspace or none)
- `windows[].zoneNumber`
- `windows[].visibility` (`"shown"` or `"parked"`)
- `workspaces[].preferredDisplay` (a display key or `null`), also part of the revision

Existing keys keep their meaning, so readers of `activeWorkspace` keep working.

**Files:** Sources/KokoCore/ReadModel/ReadModel.swift, Tests/KokoCoreTests/ReadModelTests.swift, Tests/KokoCoreTests/CommandReplyTests.swift, docs/spec/koko-state.md, docs/spec/cli.md, skills/koko/SKILL.md, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, Sources/KokoCore/Workspace/WorkspaceState.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, GLOSSARY.md, e2e/src/oracles/state.ts, e2e/src/oracles/state.test.ts, e2e/src/fixtures/koko-state.ts, e2e/src/scenarios-test/testdata/

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- `visibility` comes from `TrackedWindow.visibility` (`Visibility.swift:3-6`): `.parked` gives `"parked"`, and anything else gives `"shown"`. It is koko's belief, not a fresh frame read: a restore that failed leaves a window of a shown workspace at its park point (`docs/spec/parking-and-rescue.md`, "What you see when a restore fails"). Say so in the spec and the skill.
- `zoneNumber` is the number of the zone with that id in the workspace's current layout, or `null` with no zone.
- The revision key (`ReadModel.swift:334-341`) includes the new fields. `activeWorkspaceNumber`, `zoneNumber` and `visibility` derive from what is already in the key, so they move the revision no more often than today. Check this with the test below. `preferredDisplay` is new to the key, so it moves the revision when a preference changes.
- The e2e harness lands in the same change. `parseState` would otherwise reject the new app (it checks `schemaVersion === 6`). `obj()` ignores extra keys (`state.ts:77-87`), so only the version check, the types and the copied fixtures change. `fixtures.test.ts` checks that the Swift test still holds the copied text.
- Skill: replace Issue 01's id and parked notes with the new fields. "Use `activeWorkspaceNumber`; a window is on screen when its `visibility` is `shown`."
- `windows[].frame` and `parkedAt` were considered and left out: frames would bump the revision on every drag unless blanked in the key. They can come later.
- Preferred displays live in `settings.json` (`UserSettings.swift:29-31`). The core keeps a copy, which is not written to `state.json` and is reset at relaunch from settings (`WorkspaceState+Relaunch.swift:59`).
- With the field in the revision key, `prefer` then moves the revision and replies `changed: true` with a new revision. `cli.md:630` and the skill line "A rule command answers `changed: true` without moving the revision" change for `prefer`. App rules (`rule-set`, `rule-remove`) stay out of the revision unless the owner says otherwise.
- Skill: "A workspace's preferred display is `workspaces[].preferredDisplay`; `--if-rev` guards it."

**Owner decisions, 2026-11-27:**

- `preferredDisplay` is in `koko state` and in the revision. In an offline read (`source: "file"`) it comes from `settings.json`.
- App rules stay out of the revision.

- [ ] Test first, in `ReadModelTests`: "each display gives the number of the workspace it shows next to its id". Use the existing fixture, whose side display shows id 3 = number 2, so `"activeWorkspace":3,"activeWorkspaceNumber":2`. Add a case where the side display shows the unnumbered "Overflow" workspace: `"activeWorkspaceNumber":null`.
- [ ] Test first: a window in a zone has its `zoneNumber`. A free window has `null`.
- [ ] Test first: a hidden workspace's window encodes `"visibility":"parked"` and a shown one `"shown"`. A send into a hidden workspace gives `"parked"`.
- [ ] Test first: two states that differ only in what `activeWorkspaceNumber`, `zoneNumber` and `visibility` derive from give the same revision key as before the change. The revision moves no more often.
- [ ] Test first, in `ReadModelTests`: "a workspace's preferred display is in the model and in the revision key".
- [ ] Test first, in `EngineRequestTests`: "prefer moves the revision; a move with the if-revision from before the prefer is refused".
- [ ] Specs, glossary and skill updated, including `cli.md:630` and the skill's rule-command line for `prefer`.
- [ ] `schemaVersion` is 7 everywhere. Every exact-JSON block, the e2e fixtures and the testdata are updated in the same change, and the Comments list them.
- [ ] `cd e2e && bun test && bun run typecheck` pass.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (id-vs-number and hidden-window analyses).
- 2026-11-27: Issue 06 merged into this Issue at the owner's request (one schema bump).
