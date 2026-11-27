# 05: `koko state` gives workspace and zone numbers, whether a window is parked, and each workspace's preferred display

**What to build:** Four gaps in `koko state` made a client guess on 2026-11-27:

- `displays[].activeWorkspace` is a workspace id. The key does not say so, and after `renumber` the agent read it as the number.
- `windows[].zone` is a zone id, and zone ids change on every `template` and `variant`.
- Nothing says whether a window is parked. `windows[].display` is "shown on, or last shown on while parked" (`TrackedWindow.swift:9-12`), so windows sent into a hidden workspace still read the Dell.
- Preferred displays exist only in `koko rules`. They are not in `koko state` and not in the revision, so `--if-rev` does not guard what a `move-workspace` will put on the display it leaves (`docs/spec/cli.md:128`, ADR-0014 `:22`). The agent had to read `koko rules` separately to check the owner's "2, 3 and 5 on the Dell".

With this Issue, `koko state` (schema 7) adds:

- `displays[].activeWorkspaceNumber` (the number, or `null` for an unnumbered workspace or none)
- `windows[].zoneNumber`
- `windows[].visibility` (`"shown"` or `"parked"`)
- `workspaces[].preferredDisplay` (a display key or `null`), also part of the revision

Existing keys keep their meaning, so readers of `activeWorkspace` keep working.

**Files:** Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoCLI/KokoCLI.swift, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, Sources/KokoCore/Workspace/WorkspaceState.swift, Tests/KokoCoreTests/ReadModelTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoCoreTests/CommandReplyTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/LiveCommandSocketTests.swift, docs/spec/koko-state.md, docs/spec/cli.md, docs/adr/0014-move-hides-swap-is-explicit.md, GLOSSARY.md, skills/koko/SKILL.md, e2e/src/oracles/state.ts, e2e/src/oracles/state.test.ts, e2e/src/fixtures/koko-state.ts, e2e/src/safety/fake-desk.ts, e2e/src/scenarios-test/testdata/

**Blocked by:** none

**Status:** resolved

**Notes:**

- `visibility` comes from `TrackedWindow.visibility` (`Visibility.swift:3-6`): `.parked` gives `"parked"`, and anything else gives `"shown"`. It is koko's belief, not a fresh frame read: a restore that failed leaves a window of a shown workspace at its park point (`docs/spec/parking-and-rescue.md`, "What you see when a restore fails"). Two more cases keep `"shown"` off screen or on screen by koko's choice: a left-alone window is never parked or restored (`WorkspaceState+Switch.swift:255`), so it stays `"shown"` in a hidden workspace; and show all turns parked windows `.shown` (`WorkspaceState+ShowAll.swift:39`). Say all three in the spec and the skill.
- `zoneNumber` is the number of the zone with that id in the workspace's current layout, or `null` with no zone.
- The revision key (`ReadModel.swift:334-341`) includes the new fields. `activeWorkspaceNumber` and `zoneNumber` derive from what is already in the key. `visibility` is its own stored field, but it changes only together with `desk.shown`, membership or `showingAll`, which are already in the key (the exception, `takeVisibilities` at relaunch, `WorkspaceState+Relaunch.swift:134-136`, restarts the revision anyway). So these three move the revision no more often than today. `preferredDisplay` is new to the key, so it moves the revision when a preference changes.
- **Offline read.** `koko state` from the file is `KokoCommand.state(path:readStateFile:appName:)` (`KokoCommand.swift:143-165`), which decodes `state.json` only. A decoded state has no preferences (`WorkspaceState.swift:75-77`, `:123-126`), so `preferredDisplay` from `settings.json` needs a `readSettingsFile` reader passed through `KokoCommand.run`, `state` and `liveState`, wired in `KokoCLI.swift:16-28` with `LiveSettingsFile` and `SettingsCodec.decode`. Give the new parameter a default so the existing `KokoCommand.run(… readStateFile: …)` calls keep compiling (`CommandParserTests.swift` `:52, :139, :205, :234, :751, :863, :932`, `LiveCommandSocketTests.swift` `:219, :255`, `KokoCommandTests`).
- Preferred displays live in `settings.json` (`UserSettings.swift:29-31`). The core keeps a copy, which is not written to `state.json` and is reset at relaunch from settings (`WorkspaceState+Relaunch.swift:59`).
- With the field in the revision key, `prefer` moves the revision and replies `changed: true` with a new revision. Text that goes stale, all to rewrite in this Issue:
  - `docs/spec/cli.md`: `:128` ("`--if-rev` does not guard the preferred displays"), `:633` ("The revision does not move, because the read model holds no rules", which now holds for app rules only), `:635` ("`--if-rev` guards only what the command resolved … not the settings"), and the skill summary at `:809` (preferred displays and the id notes).
  - `docs/adr/0014-move-hides-swap-is-explicit.md:22`: add a dated amendment, since `--if-rev` now guards the preferred displays.
  - `docs/spec/koko-state.md`: `:61` ("whether it is shown or parked … the settings … None of it is in the output"), and `:13`, `:24`, `:78`; and the `ReadModel.swift` doc comment (`:3-9`), which says the file read is runtime state only.
  - `skills/koko/SKILL.md`: `:68` ("which `--if-rev` does not guard (they are in `koko rules`, not in the revision)"), the id and on-screen notes Issue 01 added (`:19`, `:23`, `:24`), the verify step that checks `zone` (`:29`), `:110` ("Map each `displays[].activeWorkspace` through `workspaces[].id`"), and the worked example (`:211`, "Safari's `zone` the id of zone number 1"). The same id and on-screen notes are in `KokoCommandHelp.swift:90-96`.
- Skill text to add: "Use `activeWorkspaceNumber` and `zoneNumber`. A window is on screen when its `visibility` is `shown` and `leftAlone` is false. A workspace's preferred display is `workspaces[].preferredDisplay`, and `--if-rev` guards it."
- The e2e harness lands in the same change. `parseState` would otherwise reject the new app: it checks the version at `state.ts:128` (`oneOf(6)`) and `:142-143`. `obj()` ignores extra keys (`state.ts:76-87`). Besides the version checks, the types and the copied fixtures, `e2e/src/safety/fake-desk.ts:27` builds a typed `KokoState` with `schemaVersion: 6`, so it changes too. `fixtures.test.ts` checks that the Swift test still holds the copied text.
- Tests that change by design, to name in the Comments: `EngineRequestTests` "prefer --clear and rule-remove write their own field once, and a no-op writes nothing" (`:2234-2265`) pins the old revision after `prefer --clear`, so its `cleared`, `removed`, `clearedAgain` and `removedAgain` expectations take the new revision. The `rule-set` tests (`:2160-2203`) and the dry-run test (`:2207-2232`) stay as they are. Any Engine test that pins an exact revision string after launching with preferred displays may move by one; not checked.
- `windows[].frame` and `parkedAt` were considered and left out: frames would bump the revision on every drag unless blanked in the key. They can come later.

**Owner decisions, 2026-11-27:**

- `preferredDisplay` is in `koko state` and in the revision. In an offline read (`source: "file"`) it comes from `settings.json`. Asked: read it from `settings.json`, or give `null` offline.
- App rules stay out of the revision. Asked: should every rule command move the revision.
- Assumed, not asked: offline, a missing or unreadable `settings.json` gives `preferredDisplay: null` and `koko state` still succeeds.

- [x] Test first, in `ReadModelTests`: "each display gives the number of the workspace it shows next to its id". Use the existing fixture, whose side display shows id 3 = number 2, so `"activeWorkspace":3,"activeWorkspaceNumber":2`. Add a case where the side display shows the unnumbered "Overflow" workspace: `"activeWorkspaceNumber":null`.
- [x] Test first: a window in a zone whose id differs from its number has that number as `zoneNumber` (in the fixture every zoned window has id equal to number, so add one, for example in zone id 3, number 1, of "Empty"). A free window has `null`.
- [x] Test first: a hidden workspace's window encodes `"visibility":"parked"` and a shown one `"shown"`. A send into a hidden workspace gives `"parked"`. A left-alone window in a hidden workspace gives `"shown"`.
- [x] Test first: states whose revision keys were equal under schema 6 still have equal keys: different park frames (`.parked(lastShown:)`), `parkedTopLeft`, titles or bindings.
- [x] Test first, in `ReadModelTests`: "a workspace's preferred display is in the model and in the revision key".
- [x] Test first, in `EngineRequestTests`: "prefer moves the revision; a move with the if-revision from before the prefer is refused".
- [x] Test first, in `EngineRequestTests`: `rule-set` and `rule-remove` still leave the revision unchanged.
- [x] Test first, in `KokoCommandTests`: `koko state` from the file gives `preferredDisplay` from `settings.json`, and `null` when `settings.json` is missing or unreadable.
- [x] Specs, ADR-0014, glossary, help and skill updated at every line the Notes list.
- [x] `schemaVersion` is 7 everywhere. Every exact-JSON block, the e2e fixtures, `fake-desk.ts` and the testdata are updated in the same change, and the Comments list them with the tests changed by design.
- [x] `cd e2e && bun test && bun run typecheck` pass.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (id-vs-number and hidden-window analyses).
- 2026-11-27: Issue 06 (opened from the ownership analysis; its open questions answered by the owner in a survey, see Owner decisions) merged into this Issue at the owner's request, so the preferred display lands in the same schema 7 bump. Three reviews of the merge (completeness, format, code) added the offline plumbing, the stale lines to rewrite, the left-alone case and the tests above.
- 2026-11-27 (build): tests changed by design: `ReadModelTests` four exact-JSON literals and the windows literal (schema 7 and the new keys); `EngineRequestTests` `prefer --clear and rule-remove write their own field once, and a no-op writes nothing` (its revision moves on the clear, its later replies keep the new one); the e2e fixtures, `e2e/src/safety/fake-desk.ts` (`deskState`, `ws()` and `put()` carry the new keys) and the seven `testdata/state-*.json` desks (schema 7); the e2e tests `e2e/src/oracles/state.test.ts` (two retitled tests, "the live fixture parses to schema 7 …" and "a schema other than 7 …", with new expectations) and the window and workspace literals edited in `e2e/src/scenarios-test/fixtures.test.ts`, `presets.test.ts` and `scenario-list.test.ts`. `rule-set` and dry-run tests unchanged and passing.

- 2026-11-27, branch `issue/05-koko-state-gives-workspace-and-zone-numbers-and-whether-a-window-is-parked`: docs(cli-agent-session-gaps): Issue 05 discovery; feat(read-model): koko state gives workspace and zone numbers, visibility and preferred displays; test(e2e): the harness reads koko state at schema 7; docs: koko state schema 7 in the spec, ADR-0014, glossary, help and skill; docs(cli-agent-session-gaps): Issue 05 review; docs: state visibility wording, evidence lists, readSettingsFile comment and Issue 05 comments; docs(cli-agent-session-gaps): Issue 05 review resolution; docs(cli-agent-session-gaps): Issue 05 re-review. Deliver: no findings to fix. Tests: exit=0 at fac88e3 (log /Users/diego.rossini/dev/rossini/macbook/diegorv-koko.spaces.worktrees/test-logs/cli-agent-session-gaps/05-deliver.log). Reviews: round 1: CHANGES_REQUESTED (.scratch/cli-agent-session-gaps/work/05/review.md, by claude); round 2: APPROVED (.scratch/cli-agent-session-gaps/work/05/review-2.md, by claude).
