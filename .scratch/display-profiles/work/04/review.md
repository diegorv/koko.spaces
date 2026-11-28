VERDICT: APPROVED

Review of `git diff main...HEAD` (HEAD 053b65ba) in the worktree `issue-04-monitor-preferences-by-slot`, checked against `.scratch/display-profiles/issues/04-monitor-preferences-by-slot.md` and `.scratch/display-profiles/spec.md`.

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests`: a monitor with slot `externo 01` arrives with no arrangement; the hidden workspace preferring `externo 01` is shown on it, not the lowest-numbered empty one. — `Tests/KokoCoreTests/MonitorPreferenceTests.swift` "a monitor arriving with no arrangement shows the hidden workspace preferring its slot": workspace 2 is the lowest hidden empty one and workspace 3 prefers `externo 01`; the DELL gets 3. The pick is at `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:58-63`. The suite passed in my run. The mutation in the saved-arrangement line below shows the suite reads the code path.
- [met] Test first: with no workspace preferring the slot, the lowest-numbered hidden empty workspace is used; with none, a new one. — Same file: "with no workspace preferring the slot the lowest-numbered hidden empty workspace is used" (gets workspace 2) and "with no hidden empty workspace a new one is shown" (a minted workspace). Both passed.
- [met] Test first: a workspace another monitor shows is never taken, even when it prefers the new slot. — "a workspace another monitor shows is never taken, even when it prefers the new slot": the panel shows workspace 3 (which prefers `externo 01`), and the DELL gets workspace 1. The pick searches only hidden workspaces (`lowestHiddenWorkspace`). Passed.
- [met] Test first: a combination with a saved arrangement ignores the preference (the saved arrangement decides). — "a combination with a saved arrangement ignores the preference" passed. I mutated `DisplayAssignment.swift:29` to `let preferred = preferredSlots` (no saved-arrangement guard) and the test failed at `MonitorPreferenceTests.swift:113` (`desk.previous[dell.id] == nil`). I undid the mutation from a saved copy, and the tree is clean.
- [met] Test first: switching profiles reads that profile's preferences only. — "the LG choosing casa reads casa's preferences only" (casa → workspace 4, where trabalho's 3 would also match `externo 01`) and "the DELL choosing trabalho again reads trabalho's preferences only" (starts on casa, gets 3, not 4). `chooseProfile` runs before `observe` (`WorkspaceState+Handle.swift:69-70`), so the pick reads the new profile. Both passed.
- [met] Test first, in `Tests/KokoPlatformTests`: `koko prefer <ws> <slot>` and `--clear` round-trip; an unknown slot is a usage error. — `Tests/KokoPlatformTests/EngineProfilesTests.swift` "koko prefer by slot and --clear round-trip through the active profile in settings.json" checks `settings.json` on disk, `koko rules`, the read model's `preferredDisplay` and the clear. "koko prefer with a slot the active profile does not have is a usage error that changes nothing" checks `.usage`, exit status 2, the choices `["built-in", "externo 01"]` and that nothing changed. EngineProfilesTests passed in my platform batch.
- [met] Specs, the glossary and the skill updated. — Updated: `docs/spec/displays.md`, `cli.md`, `koko-state.md` (schema 10), `persistence-and-recovery.md` and `menu-bar-and-login.md`; the ADR-0011 amendment; `GLOSSARY.md` (Profile and Preferred display); and `skills/koko/SKILL.md` (`prefer <slot>`, `koko rules`, `preferredDisplay`). The help text in `KokoCommandHelp.swift` matches them.
- [met] The typecheck check and the full suite pass. — I ran the typecheck (`swift build --build-tests && scripts/lint.sh`) and it passed (exit 0). `bun run typecheck` in `e2e` also passed. The targeted tests passed: every test file the branch changes, plus the suites of the code it changes (listed below). The full suite is the ship driver's to run, once before delivery.

## Checks run in this review

- relay `check-records`: no record of this tree. I cited 0 test files from records and ran 54 test files myself, all under `relay timeout`:
  - Typecheck (`swift build --build-tests && scripts/lint.sh`, bound 540 s): exit 0.
  - Core batch 1 (bound 300 s): exit 0, 483 tests in 19 suites. Suites: AppRules, CommandParser, CommandReply, CommandRequest, CommandResolver, DisplayAssignment, DisplayChangeKeepsWorkspaces, KokoCommandHelp, KokoCommand, MonitorPreference, MoveWorkspace, RandomSequence, ReadModel, RenumberWorkspace, ReorderWorkspace, Seats, SettingsCodec, SettingsWindowModel and UserSettings (each `…Tests`).
  - Core batch 2, the code the assignment change reaches (bound 300 s): exit 0, 236 tests in 14 suites. Suites: SavedArrangement, ProfileChoice, ProfileChange, DisplayChange, OwnerDisplayChange, FirstLaunch, Relaunch, Delete, OtherDisplayWorkspace, DisplaySlot, RuntimeStateCodec, Invariant, CrossingDisplays and Switch (each `…Tests`).
  - Platform batch 1 (bound 300 s): exit 0, 204 tests in 7 suites. Suites: EngineProfiles, EngineRequest, EngineSettings, EventLogLine, LiveSettingsFile, CommandLogLine and EngineArrangement (each `…Tests`).
  - Platform batch 2, the suites that use `Support/RandomEngineRun.swift` or the relaunch (bound 300 s): exit 0, 29 tests in 4 suites. Suites: EngineRandomSequence, VariantMirrorRecovery, EngineRelaunchResolution and EngineObserving (each `…Tests`).
  - e2e `bun test` on 10 files (bound 300 s): exit 0, 155 pass. Files: `src/drivers/koko.test.ts`, `src/oracles/state.test.ts`, `src/safety/seed.test.ts`, `src/scenarios-test/fixtures.test.ts`, `src/fixtures/fixtures.test.ts`, `src/catalogue.test.ts`, `src/static/scenario-lint.test.ts`, `src/safety/restore.test.ts`, `src/scenarios-test/scenario-list.test.ts` and `src/scenarios-test/presets.test.ts`.
  - e2e `bun run typecheck` (bound 300 s): exit 0.
- Mutations, each undone from a saved copy:
  - Dropping the saved-arrangement guard fails 1 test, so that test can catch the bug.
  - Dropping `!isReturning` from the preference pick fails no test in MonitorPreference, DisplayChangeKeepsWorkspaces, DisplayAssignment, OwnerDisplayChange, DisplayChange or SavedArrangement (each `…Tests`). See finding 1.
- No command reached its bound (no exit 124).
- Scope:
  - The Settings picker and `Engine.setPreferredDisplay` were removed. The Issue makes editing in Settings optional, and the old picker chose displays, not slots.
  - `KOKO_BUILT_IN` gains `profiles: []` because koko writes that key, and the `preferredDisplays` key is gone.
  - Schema 10 follows from `preferredDisplay` now holding a slot.
  - I found no scope creep beyond these.

## Findings

1. minor — `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:61`: no test covers the `!isReturning(workspace.id)` guard in the preference pick.
   - The build report and the doc comment both say the pick never takes a returning workspace. Removing the guard leaves every preference and display-change suite green.
   - Fix: add a `MonitorPreferenceTests` case where a gone display's `returning` workspace prefers the arriving monitor's slot, and assert that the arriving monitor does not get it. One way: a second monitor matches the same name rule while the first is unplugged. If slot semantics should let it take the workspace, drop the guard instead.
2. minor — `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:64` and `WorkspaceState+DisplayAssignment.swift:82` (`fillerWorkspace`): three other readers still read the preference.
   - The Issue's Notes say the preference is read "only when a monitor arrives and the combination has no saved arrangement" and "Nothing else reads it in this Issue". The three readers are a `--switch` rule's hidden workspace, a move's filler and a replug's filler.
   - The build reads that note as "no new reader". It recorded this in `work/04/discovery.md` and the ADR-0011 amendment. That keeps existing behavior, but it is a different reading from the literal one.
   - Fix: have the owner confirm the reading. Record the decision in the Issue's Comments, or remove those readers if the literal reading holds.
3. minor (owner-only) — `.scratch/display-profiles/issues/04-monitor-preferences-by-slot.md` (Comments): the line naming the old `koko prefer` keys the migration drops was not written.
   - The Notes ask for it. Only the owner's own `settings.json` can say which keys drop.
   - Fix: once the owner's file has been read, add the dropped keys (or "none") to the Comments. Until then, the migration rule in `docs/spec/persistence-and-recovery.md` stands.
4. minor — `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:164`: `workspaceDisplaysNote` leaves out the saved-arrangement condition.
   - It says "A monitor that arrives shows the hidden workspace that prefers its slot" without "when no saved arrangement covers the combination". A combination with a saved arrangement ignores the preference, so the page overstates what the preference does.
   - Fix: add the condition to the note, then update the string's test in `SettingsWindowModelTests` if one asserts it.

## Resolution

1. Fixed. `MonitorPreferenceTests` "a gone monitor's returning workspace is never taken, even when it prefers the new slot": the DELL leaves with workspace 3 as its returning one, the panel switches back so 3 is hidden, and a second DELL in the same slot arrives with no saved arrangement; it does not get 3. Dropping `!isReturning(workspace.id)` from the preference pick fails this test (checked, then undone from a saved copy).
2. Rejected for this step. Keeping the three existing readers (a `--switch` rule's hidden workspace, a move's filler, a replug's filler) keeps behavior those features already had; removing them would change behavior the Issue does not ask to change. The build recorded this reading in `work/04/discovery.md` and the ADR-0011 amendment. Only the owner can confirm or overturn the reading; if the literal reading holds, removing those readers is a follow-up Issue.
3. Rejected for this step (owner-only). Naming the dropped `koko prefer` keys needs the owner's own `settings.json`, which is outside the repository and is not read by this workflow. The migration rule in `docs/spec/persistence-and-recovery.md` stands until the owner adds the line (the keys, or "none") to the Issue's Comments.
4. Fixed. `SettingsWindowModel.workspaceDisplaysNote` now says "when no saved arrangement covers the combination"; the string's assertion in `SettingsWindowModelTests` follows it.
