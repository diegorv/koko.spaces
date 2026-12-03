# Ticket review: 09, a test pins the order of settings saves, state writes and dispatch

**Verdict: ready after fixes.** Build it now, at today's order, instead of waiting for `bug-audit-2026-12-01` 10 and 14.

Read at 4b014d58. `Sources/` and `Tests/` there are identical to eb97bf0a. Nothing was built or tested.

## The real order today (S: in the step, no suspension; T: in a task)

- (a) Reorder, Terminal rule on 1, launch handled without the loop. S `handle`, which renumbers the core's own copy of the rules (`WorkspaceState+Reorder.swift:49-50`). S `updateVariantDefinitions` (`Engine.swift:525`). S the renumber starts save task S1 for `[.appRules]` (`Engine+Settings.swift:231`, `:276`). S re-handle (`Engine.swift:533-534`). S `persist` starts write W, which awaits S1 (`Engine+RuntimeState.swift:85`, `:88`). T S1's save returns, then T W writes. S the `[.variants]` task starts (`Engine.swift:551`). S dispatch: the announce reaches the HUD at once (`EffectDispatcher.swift:214`). T `[.variants]` is saved, because the mirror adds the field (`Engine+Settings.swift:295-296`).
- (b) `nameVariant`. S handle. T W. S the `[.variants]` task starts. S dispatch, if there is anything to dispatch. T `[.variants]` is saved.
- (c) An observation that chooses trabalho. T W. S the `[.variants]` task starts (the definitions follow `currentConfiguration`, so they probably change). S the `[.activeProfile]` task starts (`:562-564`). S `dispatchReparks` sends the announce. T `[.variants]` is saved, then T `[.activeProfile]` is saved (it awaits the first, `Engine+Settings.swift:277`).
- (d) A launch through the loop whose saved profile is the chosen one. `.launched`: T W, then T `[.variants]` (`EngineVariantsTests.swift:127`). `appRulesChanged` is not in `mayChooseProfile` (`Engine.swift:557-561`). `displayProfilesChanged` chooses the saved profile, so nothing is saved.
- (e) `process(.quit(at:))`. S `cancelTitleWrite`, S the dropped check, S dispatch. T the restores, awaited (`:546`). T W. The step saves no settings, but `Engine.quit()` may save `[.variants]` afterwards (`Engine+VariantRecovery.swift:161`).
- There is no wait cycle: each task captures only the task that existed when it was created (`Engine+Settings.swift:274-278`, `Engine+RuntimeState.swift:83-88`).
- A double can read `engine.state` inside `write` under Swift 6: `RuntimeStateFile` and `Engine` are both `@MainActor` (`RuntimeStateFile.swift:6`).
- `saveSettings` is async and can be held open. Prior art: `VariantMirrorRecoveryTests.swift:119-123`.

## Blocker

- **B1. The Issue pins today's renumber order but is built after the Issue that changes it.** Decision 2 and AC2 state the eb97bf0a order. The Order line delays the build until after `bug-audit-2026-12-01` 10, whose Problem is exactly that order ("The settings write lands before the runtime write", its `:13`). Neither 10 nor 14 has a discovery, so the order they will leave is unknown. AC2 may then be false, and only a change under `Sources/` could meet it. "Resolved" also waits for E2E scenario files that do not exist (bug-audit 10 `:28`, 14 `:28`).
  - Fix (recommended): set `**Status:** ready-for-agent` and replace the Order paragraph with: "Builds now, at today's order. `bug-audit-2026-12-01` 10 changes situation (a)'s renumber entries on purpose, and 14 may change which saves carry `.variants`. Each updates this file in its own change. The test's comment on (a) names bug-audit 10." Add the same note under `## Comments` of bug-audit 10 and 14.
  - Why building now is safer for one developer: the order is verified today. Log-architecture 01-04 edit this step before Issue 10, and they would get a net. Waiting means the first-run lists copy whatever bug-audit 10 left, with nothing to compare against.
  - If the wait is kept: replace "At eb97bf0a: a renumber's settings save has *returned* before the state write begins" with "Re-read at the base. At eb97bf0a the renumber's save returned before the state write began. Pin the order bug-audit 10 left, whichever way the code awaits." Change "resolved" to "merged".

## Major

- **M1. One literal list that includes dispatch pins what Decision 3 says is not pinned.** The discovery's list for (a) (`settings, state, dispatch(announce), [.variants]`) and the order in (c) place the announce before a save that is still in a task.
  - Fix, AC1: "Each situation compares the literal list of saves (with their fields) and state writes. Each dispatched effect records how many state writes had landed when it was dispatched: after the step's write, except a quit's restores, which come before it."
  - Prior art: `EngineDispatchTests.swift:1687` reads the file inside `willCall`.
- **M2. AC3 passes without the re-handle unless the core holds no rules.** The core's reorder renumbers its own copy (`WorkspaceState+Reorder.swift:49-50`). If the launch went through the loop, the core already holds `[Terminal → 1]`. The double then sees `→ 2` even with the re-handle moved after `persist`.
  - Fix, AC3: "...on an Engine whose launch was handled by `process(.launched…)` with no loop, so the core holds no rules (as in `EngineDispatchTests.swift:989-998`). The double reads `engine.state.appRules` inside `write` and sees `[Terminal → 2]`."
- **M3. Lists written from the first run can pin an accident unless each entry is labelled.** Example from (c): swapping the variants call and the profile call gives a single save with both fields. The mirror adds `.variants` to the profile save (`Engine+Settings.swift:295-296`), and the later variants save then finds nothing to write (`:303`). That is not an ADR rule, but it changes the `settings.json written:` line (`:307`), which the spec keeps.
  - Issue 10's `writeAfterStateWrite: Set` invites that merge.
  - Fix, Decision 4: "Write each list from the trace in the discovery before the first run. Label each entry in a comment: a rule (guarded in AC4) or incidental but visible. An entry that the trace did not predict is explained under `## Comments` before it is pinned."

## Minor

- **m1. AC2 repeats an existing check and is the only timing-sensitive part.** `VariantMirrorRecoveryTests.swift:112-145` already holds a save open and checks that the next state write waits for it (100 yields at `:137`, the check at `:138`).
  - The plain list already shows that the renumber's save starts before `persist`.
  - The negative check races a bounded yield against the `@concurrent` encode (`Engine+RuntimeState.swift:147`), so "seen failing" may not fail.
  - Fix: drop AC2, and add a Comment saying that test pins the wait. If AC2 is kept, give the recipe: run the step in a `Task`, wait until the save is entered, yield as at `:137`, expect no write, release, await.
- **m2. (d) has no reordering to fail on.** Its guard is list membership: with a saved profile that is not nil, adding `.appRulesChanged` to `mayChooseProfile` saves nil.
  - Fix, AC1 (d): "...with a saved profile that is not nil, which the displays also choose."
  - Fix, AC4: list the changes: the renumber save after `persist`; the re-handle after `persist`; the variants save before it; the profile save before it; the quit's `persist` before `dispatch`; a save added to the quit; `.appRulesChanged` added to the profile list.
- **m3. "A quit" must mean the step.** Fix, AC1 (e): "`process(.quit(at:))`, not `engine.quit()`, which may save `[.variants]` (`Engine+VariantRecovery.swift:161`). Clear the recorder only after `settingsWriting` and `waitForEffects()` of the setup steps."
- **m4. The Problem section says no test looks at settings saves, which is false.** `VariantMirrorRecoveryTests.swift:112` does. Fix: "...none pins a settings save against the same step's state write or dispatch."

## Nit

- **n1. Decision 1's reason is too strong.** Closures the test owns (`saveSettings`, `FakeWindowSystem.willCall` at `:50`) can read `FakeRuntimeStateFile.writeCount`. Only the announce (`FakeHUD.swift:6`) and reading the Engine during a write need new doubles. Reword to say that. Nest the doubles in the suite (SW-42).
- **n2. Wrong line numbers in the discovery.** `WorkspaceState.swift:209-214` is `:213-216`. The reorder test is at `:989`, not `:986`.

## Scope and what I could not check

- **Scope:** one test file with about six tests fits one run. Keep it apart from Issue 10: it must land before 10's change to `Sources/`, and it can land now.
- **Not checked:** I ran nothing, so the first-run lists, whether (a) and (c) show a `[.variants]` save, `nameVariant`'s effects, and the order bug-audit 10 will choose are all unverified.
