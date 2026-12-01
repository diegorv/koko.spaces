# Issue 03 discovery: apps opened before koko come back at koko's launch

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. Line numbers are main's, before Issues 01 and 02, which move them. Builds on 01 (`WaitingPlace` in `WaitingPlace.swift`: member id, bundle id, owner workspace, pid, process start, last shown frame, display, title, provisional flag; `WorkspaceState.waitingPlaces`; the transient place clock, `PlaceClock`, whose `validUntil` maps member id to end of validity; the capture primitive, the settle step and the drop-a-place helper in `WorkspaceState+WaitingPlaces.swift`) and 02 (the capture at the drop in `relaunch`, and the validity hook that gives every place known at launch an end of validity 10 min after the launch observation's `time`). Symbols marked "(from Issue NN)" do not exist on main: read the worktree for their real names.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Fill.swift` (new): the gate, the match, the join and the HUD entries. One entry point called from `apply`, taking the observation's gated newcomers and returning the pairs taken in order (window key, place member id, workspace id, app label). Greedy match: build every (newcomer, place of the same bundle id) pair, sort by `(!frameWithin8, !sizeWithin8, !titleEqual, member id, observation index)`, take a pair when neither side is taken. Title tier needs a non-empty candidate title.
- `Sources/KokoCore/Workspace/WorkspaceState.swift`: a new transient field for bursts (next to `eligibility`, `:24`), keyed by process (pid and process start), with an `isOpen(at:)` that reads start + 60 s and a last-arrival time 04 will write. Not in `CodingKeys` (`:190`, explicit list, so nothing to add). The field, its type and its init are `package` (tests import KokoCore without `@testable`). Add it to the transient list in the doc on `extension WorkspaceState: Codable` (`:184-188`).
- `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift`: `persistedPart` (`:23-33`) zeroes the field (`state.<field> = [:]`, as `eligibility` is at `:26`). Its doc names the transient parts, so update it.
- `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`: reset the field next to `eligibility = Eligibility()` (`:53`); before the drop loop (`:75-78`, already 02's capture), compute the pids that have a record with `isLive` (`:69-74`) and `isSameBoot`; after the drop and before `observe` (`:82`), start a burst at `observation.time` for each app that is `.answered` and not in that set, and record "none" for the set. `observe` is called with `allowsCrossings: false`, the only call that does, so the fill gates on it (04 removes the gate). Collect fills through the route below; after `assignWorkspacesToDisplays` (`:87`) and the activation loop (`:93-98`), extend the `assertDesk` set at `:105-110` to `(resized ? remaining : []) ∪ (filledKeys − keys of .restore in activations)` and append `.announce(line)` to the returned effects (`:111-114`) only when something filled. The line: `<app name, else bundle id> → <workspace name>`, ` (hidden)` from `isHidden(_:)` (`WorkspaceState+DisplayAssignment.swift:96`), identical entries once, joined by ", ". Update the `relaunch` doc (`:8-41`).
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`: in `apply`, run the fill before the newcomer loop (`:322-343`) and `continue` past filled newcomers in it; it sits after the `isLeftMouseDown` return (`:314`), so a launch with the button down fills nothing. `Newcomer` and `Decision` are `private` (`:58`, `:95`): widen what `+Fill` needs to internal. The effects `relaunch` needs leave `observe` through a variant that also returns the fills: split `observe` (`:39-54`) into a core that returns `(effects, fills)` and keep `observe` as the wrapper 04 extends. Do not add 06's "filled in this run" field.
- `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift`: `joinWorkspace(at:on:_:of:)` (`:18-32`) mints the member at `:27`; add a defaulted `reusing member: MemberID? = nil` so no caller changes. The new window key still comes from `mintWindowKey` (`:21`), so it is the highest and an accordion zone gives it the last edge (`WorkspaceState+Accordion.swift:18-24`, ordered by key; no code change there).
- `Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift` (from Issue 01): a helper that removes a place and its clock entry with no `forgetPlacements` (the member is back).
- Order per pair: `joinWorkspace(reusing:)`, then `workspaces[index].recall(member)` (`Workspace.swift:85-100`; 01's capture used `remember(member)` with no exception, `:70-78`, so the active variant's placement is in `remembered` and replaces the join's free placement), then drop the place. The join display is the newcomer's display.
- Tests: `Tests/KokoCoreTests/FillAtLaunchTests.swift` (new); `RuntimeStateCodecTests.swift` (burst field is `.none` and not encoded, beside `:166-181`); `RelaunchTests.swift` `:70`, `:412`, `:435-437`; check `AppRulesTests:415`, `GatherTests:423,455`, `AccordionZoneTests:490,510`, `OwnerDisplayChangeTests:173`, `ShowAllTests:386`, `SendTests:113`, `BelowTheBarTests:159`. Those use `persisted: state` in the same boot with the same pids and starts, so their records re-match live and no place exists: expect no change, and record that.
- Docs: `docs/spec/persistence-and-recovery.md` `:71` (same boot, add N3), `:97` and `:105` (rewrite, headings word for word: `docs/manual-checks.md:301,323` link to them; "Logging back in" becomes `core` · `tested`); `docs/spec/zones-drag-and-snap.md:65` (drop "a missing app takes no edge"). Hand-check wording: pending, Release gate items 2, 4, 5.

## Plan

1. Tests first in `FillAtLaunchTests`, one per checkbox; run, see them fail on behaviour, not on a build error (stub the field and entry point only if needed to compile). Commit.
2. Burst field: declare, reset in `relaunch`, zero in `persistedPart`; start/none at launch. Tests: codec and `runtimeStateChange == .none`, "no burst for a re-matched process", "none for a process that does not answer". Commit.
3. `joinWorkspace(reusing:)` and the match in `+Fill`, called from `apply` under the launch gate. Tests: tiers, greedy, gate cases, build mode, unsettled launch, later observation routes as today. Commit.
4. `recall`, place drop, `assertDesk` restore set (no double restore, accordion last edge), parks for hidden places. Commit.
5. HUD line at the end of `relaunch`. Commit.
6. Update `RelaunchTests` and check the seven relaunch tests in other files; then docs with Evidence names equal to the final test names. Run `swift build --build-tests && scripts/lint.sh`, then `swift test` (the config's `suite` also runs `cd e2e && bun test && bun run typecheck`). Commit.

## Prior-art tests

- `RelaunchTests.swift:6-45` fixtures: `terminal(_:processStart:)` (`:11`), `persisted()` (`:23`, members 1 and 2, member 1 in the right-half zone), `relaunch(_:apps:bootSession:)` (`:34`), `otherBoot` (`:9`), `onWorkspace2()` (`:204`, window 12 in hidden workspace 1), `atParkPoint`, `centred`.
- `RelaunchTests.swift:435-` (reboot with a "Music" workspace 2 holding member 2) for the hidden/shown mix.
- `SeatsTests.swift:30-45` (`chrome(_:pid:)`, `chromeApp`, `desk()`; process start is pid x 10, so pid 701 differs from 601) for the three-Chrome desk; `Support/TwoDisplayDesk.swift` and `Fixtures.arrangementA` for the built-in display in workspace 5. `Fixtures.observation(displays:apps:time:)` takes `time` (`Fixtures.swift:89`). `put(... inZone:)` in `SeatsTests.swift:67` snaps a window to a zone.
- `RuntimeStateCodecTests.swift:166-181` for the transient-field `.none` and not-encoded checks (from Issue 01 the clock cases sit beside them).
- `AccordionZoneTests.swift` `markedDesk()` (`:60`) and `restores(_:)` (`:127`) for the last-edge and restore-order checks; `BelowTheBarTests.swift:159` for the relaunch's `keepBelowBar` order.

## Risks

- Same-process tests: `RelaunchTests` `:412` and `:435-437` use Terminal pid 501 with start 5_010, the persisted record's own process, in another boot. The gate (process differs) blocks the fill, so these tests do not expect a fill until the fixture gives the new process a start more than 0.5 s off (`terminal(..., processStart: 6_000)`) or a new pid. Change the fixture, not the gate. `:412` has the same problem for Chat (pid 503, start 5_030): give it a new start too, or its window 31 is a newcomer and its place stays waiting. The Issue's tests bullet now says this.
- `:412`: window 12's place is in hidden workspace 1, so the fill parks it. "nothing on screen moves" and the all-shown assertion change with the fill; window 11 (centred off every display) is still rescued with a new member.
- Pairs are taken once over all newcomers, then joined; windows keys are minted in the pair order, which is not observation order. Pick pair order and say so in the test names; accordion order follows keys.
- `assertDesk` skips a shown window on its own display unless it is in `restoringShown` (`WorkspaceState+Switch.swift:258`): a filled window of a shown place must be in the set or it keeps its join frame. A window that opened on display A whose workspace B shows is restored by B's pass and skipped by A's `(nil, .shown)` branch (`:270`).
- `keepBelowBar(beingMoved: [])` (`:114`) runs on the post-fill desk; a filled window restored below the bar must not get a second restore.
- The HUD needs the app name and the hidden flag, so build it after the activations; a fill that `recall` puts in a zone whose display is gone is dropped by `recall`, leaving the free placement.
- An entry must not leak: the burst field is keyed by process, pruned only by 04.

## Defaults taken

- The launch gate is `decision.allowsCrossings == false`, as the Issue says.
- Burst key: pid and process start; "none" is stored as an ended burst, so 04's "never reopens" needs no second state.
- Pairs are joined in the order taken; HUD order is the same order.
- A place with no clock entry counts as not valid (cannot fill).
- No effect from `observe` leaks to `relaunch` except through the new variant; `observe`'s own HUD merge is 04's.
