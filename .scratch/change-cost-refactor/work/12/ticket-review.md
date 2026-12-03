# Ticket review: Issue 12, the reducer's `apply` is one line per Event

**Verdict:** worth doing only as a narrow, last-priority tidy, and not ready as written. The discovery's case table is right. Three things are wrong: the Issue leans on Issue 07's replay, which Issue 07 no longer builds; its count of two-line cases is wrong; and its measure names a script that prints no cognitive complexity.

**What I read.** The code at 4b014d58; nothing under `Sources/` changed since eb97bf0a. The Issue set at 5e9bd80e, plus the other reviews' uncommitted edits to Issues 03-11 as of my last read; Issue 12 is unchanged in that tree. In full: Issue 12, `work/12/discovery.md`, `WorkspaceState+Handle.swift` and `WorkspaceState+SwitchCheck.swift`. In part: the function lists of the nine target files, Issues 04, 07 and 08 with their discoveries, `log-architecture-2026-12-03` Issues 02 and 03 with their discoveries and reviews, `scripts/health.sh`, `.swift-format` and the `relay-ledger` branch. I built and ran nothing.

## Is it worth doing

`apply` stays a 50-clause switch, with cyclomatic complexity of about 51 after the move. What the Issue really buys: about 80 lines of rules leave the dispatcher and sit beside their neighbours. The profile walk goes beside `chooseProfile`, the park landing beside `isParkPoint`, and `firstLaunch` (35 lines, `:286-320`) beside `relaunch`. `Handle.swift` then keeps only `handle`, `apply` and two display lookups. That gain is real but small. The cognitive complexity of `apply` goes from 32 to about 3 because it moves into the new methods, not because any goes away. Against it: the Issue waits for four Issues, two of them in another folder. The value sits in the five cases with real logic. `toggleBuildMode`, `focusDisplay` and `showAll` already name their rule, and three other cases are one assignment each.

## Verified

- `Event` has 53 cases. `apply` (`:53-233`, 181 lines) has 50 clauses. 37 already call one rule, in 2 lines each. 13 clauses (16 events) hold 103 lines: launched 5 (`:55-59`), observed 18 (`:60-77`), parkLanded 15 (`:78-92`), the four switch events 11 (`:95-105`), displayProfilesChanged 33 (`:148-180`), and eight small cases of 2 or 3 lines.
- No case shares a local with another. What `handle` does after the switch (`:38-49`) reads only `event`, the effects, and values taken before `apply`.
- Most targets fit their neighbours. `setWaitingPlaceSettings` and `setPointerFollowsDisplay` match `setAccordionPadding` (`Accordion.swift:164`). `adoptAppRules` matches `adoptDisplays` and `adoptVariantDefinitions`. `toggleBuildMode` sits beside `setBuildMode`. `pointerFollowsDisplay` is read at `Switch.swift:98`. Findings 7 and 8 are the exceptions.
- `Blocked by: 04, 08` is right. Issue 04 deletes `announcesShowAllEnded` (`:247-256`), right after `joining` (`:235-245`), which this Issue moves; the two edits sit on adjacent lines and would conflict. Issue 08 rewrites `:85-89`.
- The outside wait is complete. `log-architecture` 02 (`:25-26`, `:37`, `:53`, `:229`) and 03 (`:71-77`) are the only other pending edits of `apply`. `bug-audit-2026-12-01` 01 edits only the tail of `handle` (`:47-49`), so it does not conflict. `bug-audit-2026-11-30` 09 is covered through 08.
- One agent run fits: about 90 lines move into 13 methods across 9 files, and all 20 test files the discovery names exist. No split is needed now. The guard check (one wrong edit per family) is realistic: five runs of one test file.

## Findings

**Blocker**

1. **The replay is gone.** Issue 07 now builds none ("No replay fixture … Issue 12 carries its own comparison", 07:13), and Issue 08 dropped it too. Yet Issue 12 still names "The replay fixture of Issue 07" (12:6), "Issue 07's replay is green" (12:27) and "The replay is deleted" (12:28). The owner picks one of two fixes:
   - **(a), recommended; it keeps spec story 19.** Replace 12:27-28 with: "**A replay guards the moves, on this branch only:** before the first move, a test records, for the seeds of `RandomSequenceTests` (1, 42, 20_261_117), a digest of the encoded state and of every step's effects (design: `work/07/discovery.md`, part A). It is recorded twice at the base, in two processes; if the two differ, it is dropped and the notes say which digest differed. It is seen failing on one deliberate wrong edit, compared after each family, and deleted with its fixture in the last commit, so relay's squash never brings it to main." In 12:6, write "A replay recorded at this Issue's base guards the moves."
   - **(b), cheaper.** Drop the replay and rely on the wrong edits of finding 5 and the suite. Story 19 then has no Issue left; say so in the spec's Out of Scope.

**Major**

2. **The count of two-line cases is wrong, and collapsing them is churn.** Joined, `.launched` calling `launch(from:observation:bootSession:variants:)` is 189 columns, a fifth case over the limit. `.pointer` is about 123 once `log-architecture` 02 adds `dropped:`, a sixth. Collapsing the 37 working two-line cases also rewrites 74 lines for layout alone. Replace the "One line per case" criterion with: "**One call per case:** every case of `apply` is its `case` line and one `return` line that calls its rule; no case holds any other statement." Drop the Decision "Four cases are too long…" and the discovery's "collapse remaining two-line cases". This departs from the wording of story 29, so it is the owner's call; the function still reads as an index.
3. **`scripts/health.sh` prints no cognitive complexity.** It runs `lizard -l swift --csv` (`:139`) and lists only cyclomatic complexity over 10. Issues 07 and 11 now use `lizard -Ecognitive`. Write in "Measured": "the cyclomatic complexity of `apply` from `scripts/health.sh` and its cognitive complexity from `lizard -l swift -Ecognitive Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, before and after, recorded …".

**Minor**

4. **Scope.** Add the Decision: "The five cases with real logic are the point. The eight small ones move only if the five are done with room left; if they stay, the notes say so." This is the owner's call, and it keeps the replay of finding 1 within one run.
5. **Name the guard edits,** so no family is guarded by an edit any test would catch. Add to the first criterion: "the launch: treat every persisted state as not resumable; the observation: compute the settled test after `observe`; the landed park: drop the park-point test; the switch group: drop the "No workspace" announcement; the profiles change: drop `guard isFirst`. The notes name each edit and the test that failed." The discovery cites `ProfileChangeTests`, which never calls `handle(`. The tests that drive that event are `SavedArrangementTests.swift:557` and `:595`, and `ProfileChoiceTests`.
6. **The Decision on private helpers names only one of two.** `joining` (`:237-245`) is also private, and only the observation uses it. Write: "The two helpers private to this file, `firstLaunch` (used by the launch) and `joining` (used by the observation), move with their only caller."
7. **The switch group reads `apply`'s parameter `event`** (`:96`, `:102`), so its rule takes the whole Event, unlike every other rule. Add the Decision: "The switch group's rule takes the Event, as `switchRoute(of:)` does, because a refused `switchToNumber` re-reads its number." Name it `followSwitchRoute(of:)`, not `switchByEvent(_:)`.
8. **Two proposed overloads differ only by label order or optionality:** `delete(_:on:into:)` beside `delete(_:into:on:)` (`Delete.swift:56`), and `focusDisplay(on:)` beside `focusDisplay(_:)` (`Switch.swift:159`). A `DisplayID` promotes to `DisplayID?`, so a call inside the new method with the wrong labels calls itself forever. Use the `naming:` label of `displayActedOn(naming:)` for all three methods that resolve a display: `focusDisplay(naming:)`, `createWorkspace(named:naming:)` and `delete(_:into:naming:)`. Add: "`delete` keeps its fallback to the target display when the named one is gone (`:226-227`); it is not `displayActedOn(naming:)`, which refuses." Make the file criterion checkable: "in the file and under the name the discovery's table gives (with these renames), or the notes say why not".
9. **No multi-display line.** Add after the Problem paragraph: "Multiple displays: no behavior changes. The moved cases that concern several displays (the observation's display-change gate, the profiles change, and the focus, create, delete and switch cases that name a display) are tested on built states only; the owner has not tested them by hand on two displays."

**Nit**

10. **"After every commit".** Relay squash-merges, so the family commits exist only in review. Write "after each family; the notes list the runs".

**Not checked:** which branches of each case the tests cover; whether `swift format lint` accepts each joined line (moot under finding 2); the case bodies after `log-architecture` 02 and 03 land, which are not written yet.
