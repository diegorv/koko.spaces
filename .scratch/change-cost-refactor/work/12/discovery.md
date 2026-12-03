Filed as Issue 12. This discovery was written under the draft number 11, so "ticket 11" in the text below means this Issue; the other ticket numbers it names are draft numbers too (draft 08 is Issue 09, 09 is 10, 10 is 11, 11 is 12).

Lines at eb97bf0a (`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, 321 lines). Nothing was built or run.

## Disagrees with the spec

- **M5's start condition is incomplete.** The spec says M5 starts after M3 and the three Issues. Three more edits hit this file: M2's core-traits Issue replaces the pre-launch `default:` (`Handle.swift:28-31`) and `announcesShowAllEnded` (`:251-256`, `default: true`); M3's frame accessor replaces the two-case switch inside `.parkLanded` (`:85-89`). Start after those too.
- **logging-audit 11 has landed** (f069ca3b), so the numbers here already hold its switch case (`:95-105`) and `createWorkspace` guard (`:123`). log-architecture 02 and 03 have not (`grep observationGate|DropReport Sources` is empty). No replay fixture exists yet (M3's Issue is not built); find it by name at build time.
- **"One line per case" cannot hold for 4 cases.** Joined, they pass the 120-column limit (`.swift-format`): `setAccordion` (121), `moveWorkspaceToDisplay` (127), `swapShownWorkspaces` (121), `seatApp` (135). They stay `case` plus one `return` line. `.pointer` may join them after Issue 02 adds `dropped:`.

## Files that change

`apply` is `:53-233`, 181 lines: 50 `case` clauses for 53 events (`:95` takes four). **37 clauses (37 events, 74 lines, 2 lines each) are already one rule call**: `:93-94`, `:106-117`, `:120-121`, `:125-128`, `:131-138`, `:181-222` (21 clauses), `:228-231`. **13 clauses (16 events, 103 lines) hold logic.** Moved: about 90 body lines (28 are comments, which move with the code); each case becomes one `case ...: return rule(...)` line, so `apply` shrinks to about 55 lines.

| Lines | Event | Lines | Does what, touches | New method, file |
|---|---|---|---|---|
| 55-59 | launched | 5 | resumable choice: `firstLaunch` or `relaunch`; whole state | `launch(from:observation:bootSession:variants:)`, +Relaunch |
| 60-77 | observed | 18 | `isSettled`, `chooseProfile`, `observe`, lock and button test, `rescue`, `joining`; activeProfile, windows | `observeAndRescue(_:)`, +Observed (takes `joining`, `:237-245`, only user) |
| 78-92 | parkLanded | 15 | size from visibility, `isParkPoint`, sets `parkedTopLeft` | `recordParkLanding(of:at:)`, +Observed (beside `isParkPoint`, `:765`) |
| 95-105 | switch x4 | 11 | `switchRoute(of:)` result to four rules, `noWorkspace`; desk | `switchByEvent(_:)`, +Switch (keeps the `event` parameter) |
| 118-119 | focusDisplay | 2 | `connected(...)` lookup | `focusDisplay(on: DisplayID?)`, +Switch (`:159`) |
| 122-124 | createWorkspace | 3 | `displayActedOn` guard | `createWorkspace(named:naming:)`, +Switch (`:212`) |
| 129-130 | toggleBuildMode | 2 | `desk.view != .building` | `toggleBuildMode()`, +BuildMode (`:45`) |
| 139-141 | setWaitingPlaceSettings | 3 | one field | `setWaitingPlaceSettings(_:)`, +WaitingPlaces |
| 142-144 | setPointerFollowsDisplay | 3 | one field | `setPointerFollowsDisplay(_:)`, +Switch |
| 145-147 | appRulesChanged | 3 | one field | `adoptAppRules(_:)`, +AppRules (`adopt*` as `:51`, `:55` of DisplayChange, VariantDefinitions) |
| 148-180 | displayProfilesChanged | 33 | removed-profile and slot-rename walks on `savedArrangements`, `displayProfiles`, `activeProfile`, first-event choice | `adoptDisplayProfiles(_:active:)`, +ProfileChoice (28 lines now) |
| 223-224 | showAll | 2 | ternary `endShowAll`/`showAll` | `toggleShowAll()`, +ShowAll |
| 225-227 | delete | 3 | `connected` lookup (local shadows `connected(_:)`, `:260`), `targetDisplay` | `delete(_:on:into:)` overload, +Delete (`:56`) |

## Shared code and what cannot move as is

- No clause shares a local with another. `acceptedFreePlacement` is read only by `.pointer` (`:229`); log-architecture 02 adds `dropped:` to that line, `handle` (`:25`, `:37`) and `apply` (`:53`). It stays a pass-through.
- After the switch `handle` runs `announcesShowAllEnded(event)` (`:38`), `if case .observed` for `admitted` (`:41`), `relayoutAccordions` and the `.restore` bookkeeping (`:44-49`). All read `event` or `effects`, none a case local. `handle` stays as is.
- `firstLaunch` is `private` in this file (`:286`): if `launch` goes to +Relaunch, move it too or loosen it. Default: move it (35 lines, pure move).
- `.observed` (`:71-77`): `isSettled` (`hasSameDisplays` and `!isDeskReassertPending`) and the profile line must run before `observe`, which adopts displays and sets the re-assert flag. Moving the lines in order keeps that. Issue 03 turns `:71-77` into `let gate = observationGate(for:)` plus `gate.ignored == nil, gate.isSettled, !gate.waitsForButtonUp` (work/03/discovery.md: "Never ask the query after `decide` has run"); the body to move is then shorter. Issue 03 also edits `:74`'s lock test. Port Issue 03's version, not today's.
- Issue 02 also edits `.pointer` and the two signatures. Re-read `apply` after both Issues land.

## Plan (tests first, each seen failing)

1. At the base: `KokoCoreTests` and M3's fixed-seed replay green. The replay is the net across builds; the random generator covers about 42 of 53 events.
2. Per family, one `refactor:` commit, pure move, no test edited. Before moving, a deliberate wrong edit in the rule (observed: read `isSettled` after `observe`; displayProfilesChanged: drop `guard isFirst`; parkLanded: drop the `isParkPoint` test) must turn a named test red: ObservedTests, ProfileChangeTests, SavedArrangementTests, MembersOnEveryDisplayTests. Revert. If none fails, add one `test:` commit first (a gap, not assumed).
3. Order: the 8 one-expression rules, then displayProfilesChanged, parkLanded, switch, observed, launch.
4. Last commit: collapse remaining two-line cases, delete the replay fixture, run `scripts/health.sh`, record `apply`'s numbers in this folder's README (spec `:123`).

## Tests that cover the inline cases

launched: FirstLaunchTests, RelaunchTests, PlacesAtLaunchTests, FillAtLaunchTests. observed: ObservedTests, RescueTests, ProfileChoiceTests, ProfileChangeTests. parkLanded: ObservedTests, MembersOnEveryDisplayTests. switch family: SwitchTests, SwitchCheckTests, FocusedDisplaySwitchTests, PreferredDisplaySwitchTests. displayProfilesChanged: ProfileChangeTests, SavedArrangementTests, DisplaySlotTests. settings events: WaitingPlaceTests, AppRulesTests. showAll: ShowAllTests. delete: DeleteTests. buildMode: BuildModeTests. All plus RandomSequenceTests (all under Tests/KokoCoreTests). Per-branch coverage was not checked.

## Defaults taken (open questions)

- One Issue, not split: about 90 moved lines in 13 methods across 9 files, each a pure move behind existing tests. If it runs long, split as (a) the 8 one-expression rules, (b) the five rules with real logic.
- `apply` stays one exhaustive switch with no `default:` (SW-40); the new methods are `mutating` extension members, internal (SW-26), documented where the contract is not obvious (SW-29); `private` helpers stay in their file (SW-30 unchanged).
- Complexity after (not measured): a flat switch still has cyclomatic about 51 (one per clause; the spec's 54 counts every event), down from 76. Cognitive goes from 32 to about 1-3. The gain is that `apply` reads as an index, not that it is simpler to count.
- `.delete` keeps its own `connected` expression (pure move); calling `connected(_:)` is identical but left to a later change.

## Risks

- Highest: `.observed` order (above) and `.displayProfilesChanged`, which mutates `savedArrangements` while reading the old `displayProfiles`: move the whole body with its comments, reorder nothing.
- The 4 over-length cases may tempt renaming parameters; do not.
- Three Issues (02, 03, M2/M3 traits and accessor) can invalidate this table's line numbers; re-read `apply` before starting.
