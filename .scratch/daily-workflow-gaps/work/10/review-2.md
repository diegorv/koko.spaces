VERDICT: APPROVED

Re-review, round 2, of the fixes after 2c5c79f (3392e6f, 3488af0, f88e4cf, 2b3f0a8, 3a1769c, 4a11a25) on branch `issue/10-a-closed-chrome-window-leaves-its-workspace`.

## Previous findings

| # | Severity | Status | Evidence |
| --- | --- | --- | --- |
| 1 | blocker | resolved | The rule no longer infers "closed" from an AX omission. `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:115-120`: a window CG still lists is gone only when `observation.destroyedWindows` holds its id **and** its app answered without it. An unanswered app (`answered[pid] == nil`) keeps it. The inactive-Space case is covered by `ObservedTests."a shown window and a parked one that CoreGraphics lists and their app leaves out, with no destroyed notification, as on an inactive Space, keep their membership and placement"` (`state == before`). The plumbing is in place: `AccessibilityWatcher.swift:112-120` maps the destroyed element to its watched id with `CFEqual`, `LiveObservationTriggers.swift:99-102` notes it before it asks for a scan, and `LiveWindowSystem.swift:31`, `:67`, `:70-73` keep it while CG lists it and pass it into the Observation. Mutation checks on a scratch copy: removing the destroyed clause fails the closed-window test 4 times (ObservedTests.swift:229, 232, 233, 234). Removing the "app answers without it" part fails `"a destroyed window its app still lists keeps its membership and placement"`. discovery.md:6 says Chrome releases the ghost id when it opens another window, so a stale destroyed id cannot attach to a reused id. |
| 2 | minor | resolved | Spot-checked 12 remapped `WorkspaceState+Observed.swift` ranges in `docs/spec/displays.md` and `docs/spec/parking-and-rescue.md` (for example `:122-131`→`:133-142`, `:214-217`→`:225-228`, `:302-310`→`:313-321`, `:164-170`→`:175-181`). Each HEAD range opens on the same code as main's range. In windows-come-and-go.md, `:106-121` (rule), `:157-193` (tab swap) and `:247` (`forgetWindow` loop) match HEAD. |
| 3 | minor | resolved | Under the destroyed rule, a background tab whose id stays listed is kept, as on main. New test `ObservedTests."a tab switch whose old tab id stays listed, with no destroyed notification, keeps the old window and the new tab joins as a new window"` passes, and windows-come-and-go.md:85 describes both the kept background tab and the destroyed (closed) tab. |
| 4 | nit | resolved | `WindowListEntry.isOnScreen` and its sliver claim are reverted (3488af0). `git diff main...HEAD` no longer touches `WindowListEntry.swift`, `WindowListReader.swift` or `WindowListReaderTests.swift`. windows-come-and-go.md:61 says only that a parked window stays because its app lists it and never said it was destroyed. |

## Acceptance criteria re-checked

- [met] Test first: a core or Engine test with a window whose CG id stays listed but whose app no longer has it (the signal found above) fails before the fix and passes after it; the window leaves its workspace and its placements. — `ObservedTests."a window its app said was destroyed and no longer lists leaves its workspace while CoreGraphics still lists it, and a parked one of the app stays"` (Tests/KokoCoreTests/ObservedTests.swift:215-235) lists window 32 in CG, leaves it out of Chrome's answer and marks it destroyed (the signal discovery found). It expects the window untracked, with no member, placement or `lastFocused`. It fails 4 expectations on a copy with the destroyed clause removed and passes on HEAD (ObservedTests 42/42).
- [met] A parked window of the same app is not forgotten. — In the same test, parked window 31 stays (`state.windows.keys == [kept]`, workspace 1 unchanged). Two more cases are covered: a parked window that its app leaves out with no destroyed notification (the inactive-Space test, `state == before`), and a destroyed id that its app still lists (`"a destroyed window its app still lists..."`).
- [met] `docs/spec/windows-come-and-go.md` says how a closed window that keeps its CG id is noticed. — windows-come-and-go.md:61 covers how the destroyed notification arrives, how koko gets the id from the watched element, and that the id is kept while CG lists it. It also says why the 2 s id check misses the window, and that an omission without a notification (another Space, background tabs, parked) keeps the window. The fullscreen Open point is gone from the Open points section (:172).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 (0 warnings) and `scripts/lint.sh` exit 0 at the worktree root. Targeted test files pass (see Checks run). The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): a Chrome window closed with its close button, with ⌘W, and Chrome's last window, each leave `koko state` within two scans; a parked Chrome window in a hidden workspace stays. — Still not done: the Issue's Comments have no record. This runs after install, which is deliver's step, so it does not hold the verdict back.

## Findings

None open or new.

## Checks run (worktree root, each read from its own exit status)

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`:
  - ObservedTests: 42/42.
  - WindowListReaderTests: 2/2.
  - RelaunchTests: 21/21.
  - RescueTests: 9/9.
  - RandomSequenceTests: 4/4.
  - CrossingDisplaysTests: 22/22.
  - EngineObservingTests: 10/10.
  - EngineRandomSequenceTests: 3/3.
- Mutation checks, on a scratch copy outside the repo:
  - Without the destroyed clause, the closed-window test fails.
  - Without the "app answers without it" conjunct, the destroyed-but-listed test fails.
- Regressions: `git diff main...HEAD --numstat -- Tests` shows only additions (120 lines in ObservedTests.swift). The deleted left-alone test and the on-screen-key test were added on this branch, and they went with the reverted flag. Dropping the left-alone exemption is safe under the new rule: a minimized, hidden or fullscreen window gets no destroyed notification.
- Scope: the fixes stay in the gone rule, the destroyed-id plumbing, their tests and the spec line references. No scope creep.

## Not verified

- The watcher's `CFEqual` lookup, the trigger and `LiveWindowSystem`'s destroyed set have no automated test. I did not run them against Chrome. The manual check after install is the only end-to-end proof.
- If Chrome still lists the window in AX when the scan the notification asks for runs, the window is forgotten only at a later scan that something else triggers. discovery.md:9 measured AX at 0 windows by then, so I read this as unlikely.
