# Issue 02 discovery: places survive a close before quit and a reboot

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. Builds on `work/01`: names marked "(from Issue 01)" do not exist at 4c3bf683 (`WaitingPlace.swift`, `WorkspaceState+WaitingPlaces.swift` and `waitingPlaces` are new in 01). Take the real names from `work/01/discovery.md` and the merged code: the record and its provisional flag, the transient place clock (`PlaceClock`, whose `validUntil` maps member id to end of validity), the capture primitive (window, kind, validity), the gone-window branch, the settle step (expiry only) and the validity hook in `relaunch`. Line numbers below are 4c3bf683 and shift once 01 is merged.

## Files that change

- `Sources/KokoCore/Workspace/WaitingPlace.swift` (from Issue 01): `PlaceClock` gains a `package` property `closedAt: [MemberID: Duration]` beside `validUntil` (a place has an entry in one or the other), and the 30 s constant goes next to the 10 min one. `persistedPart` already zeroes the clock as a whole (`RuntimeStateChange.swift:23-33`), so that file changes only if its doc (`:12-15`) lists the clock's contents.
- `WorkspaceState+WaitingPlaces.swift` (from Issue 01):
  - the gone-window branch (replaces `forgetWindow(key)` in the gone loop, `WorkspaceState+Observed.swift:284-286`, after the tab-swap re-bind `:272-282`): process still runs (pid in `observation.apps` with a start within `processStartTolerance`, `WorkspaceState+Relaunch.swift:6`) becomes the capture primitive with the provisional kind, no validity, close time = `observation.time`;
  - the settle step (called at the top of `apply`, `:265`) gets a first stage before expiry: per provisional place, process seen running and `time` - close > 30 s deletes (drop path with `forgetPlacements(of:)` everywhere, as expiry does); process gone makes it waiting, validity = `time` + 10 min; else unchanged. Expiry skips provisional places and runs after the first stage, so a place just settled is not expired in the same observation (its validity is in the future anyway).
  - a capture-at-launch helper used by `relaunch`: the four-way table of the Issue (no bundle id: `forgetWindow`; other boot: waiting; same boot and process gone: waiting; same boot, process runs, window not listed: `forgetWindow`), then the on-disk provisional places (other boot: all waiting; same boot: gone process waiting, running process deleted with `forgetPlacements`).
- `WorkspaceState+Relaunch.swift`: the drop loop `:75-78` (`where !(isSameBoot && isLive(window.binding))`, `isLive` `:69-74`) calls the helper instead of `forgetWindow`; the process check needs its own function, since `isLive` also requires the window id to be listed. Then settle the disk's provisional places, then 01's validity hook (`:51-58`, before `observe` `:82`) now covers all three groups: on disk, captured at the drop, settled there. Update the `relaunch` doc `:8-41` ("Unmatched records are forgotten"). `quit(at:)` `:217-222` is untouched (a provisional place is written as it is).
- `WorkspaceState+Observed.swift`: only the gone loop and the `apply` call site; update the `apply` doc `:245-264`. `WorkspaceState+Membership.swift`: `forgetWindow` unchanged (capture is 01's).
- `WorkspaceState.swift` / `RuntimeStateChange.swift`: only if the 01 clock type is declared there. No schema change.
- Tests: new `ProvisionalPlaceTests.swift`, `PlacesAtLaunchTests.swift`; edit `WaitingPlaceTests.swift` (Issue 01's "gone while the process runs is forgotten" test flips), `VariantTests.swift:428-433` ("A close" step), `RelaunchTests.swift:70` and `:435-487` (name line `:437`), `CrossingDisplaysTests.swift:1201`, the listed relaunch tests of other files, `RandomSequenceTests.swift:220-229`, `Support/RandomEvents.swift:803-815`.
- Docs: `docs/spec/windows-come-and-go.md` (heading at :89, body :91, Evidence :93; Fixed values table :189-191), `docs/spec/persistence-and-recovery.md` (:71-77, :97-103, :105-111; Evidence lines :77 and :111 cite `RelaunchTests` `:70` by name). Keep the two headings at :97 and :105 word for word (`docs/manual-checks.md:301,323` link to them).

## Plan (test first, one commit each)

1. ProvisionalPlaceTests: window gone with the same pid and start leaves a provisional place (fields, untracked, `lastFocused`/`focusHistory`, `remembered`, crossing workspace forgets, codec round trip, `runtimeStateChange` `.none` for a close-time-only difference and no close time in the encoding). Then the gone-window branch. Flip 01's test "a window gone while its process still runs is forgotten" (`WaitingPlaceTests`, from Issue 01) and the "A close" step of `VariantTests.swift:428-433` (01 keeps app 601 running with no windows, which is now a provisional place; expect `placements` gone and the place in `remembered`) to the new behaviour in the same commit. Then run `ObservedTests` and `SeatsTests`.
2. Settlement tests (0.1 s, 29 s, 30.1 s, 2 h sleep, 29 s then 50 s gone, start drift counts as gone, locked observation, expiry skips provisional, settled-then-not-expired) then the first settle stage.
3. PlacesAtLaunchTests for the capture table, then the helper and the drop change. Update `RelaunchTests` `:70` (rename; two waiting places, `remembered` holds the placements) and the reboot test `:435-487` (a waiting place per record) with it; run `:412`.
4. Launch settlement of provisional places on disk and the 9 min 59 s / 10 min 1 s validity for all three groups; extend 01's hook.
5. `CrossingDisplaysTests.swift:1201`: capture the crossed-into workspace before the close; it now `knows` the member through `remembered`, the workspace `home` it left does not. Run the other relaunch tests (AppRulesTests:415, GatherTests:423,455, AccordionZoneTests:490,510, OwnerDisplayChangeTests:173, ShowAllTests:386, SendTests:113, BelowTheBarTests:159); change only those that see a place.
6. Random sequences: `relaunched(from:)` same-boot branch restarts one app (new `nextPID` at `RandomEvents.swift:100`, new window ids from `:1166`, so its `processStart` = pid changes) before `observation()` (`:1213`); `RandomSequenceTests.swift:228` replaces `kept == 0` with "every window record of `before` is a place with the same member id".
7. Docs (W and P), then typecheck and the full suite.

## Prior-art tests

- `RelaunchTests.swift`: `persisted()` `:23`, `relaunch(_:apps:alsoListed:bootSession:)` `:34`, `terminal(_:processStart:)` `:11`, `otherBoot` `:9`, `onWorkspace2` `:204`; the drift test `:70-93` is the model for the launch table.
- `Fixtures.observation(...time:)` (`Support/Fixtures.swift:89`) sets `Observation.time` (a `Duration`); `Fixtures.app` gives `processStart = pid * 10`; `launchedState` `:111`; `expectInvariantsHold` `:149`. A window gone while its app runs: `ObservedTests.swift:137` (id missing from the list), `CrossingDisplaysTests.swift:1201` (app answers with `windows: []`), `VariantTests.swift:409-433` (whole app removed: that one is a waiting place by 01, and its `placesAnywhere` reads `remembered`).
- Codec round trip: `RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))` as in `RandomEvents.swift:811`; `RuntimeStateCodecTests.swift`.

## Risks

- Tests outside the Issue's Files that close one window while its app runs (they now create a provisional place and put the id in `remembered`): `ObservedTests.swift:137`, `:148`, `:175`, `:211-232` (destroyed window), `SeatsTests.swift:831` (`deskSeatingAway`, used from `:852` to `:1124`). They assert members and placements, not `remembered`, so they likely pass; run them and name any that change in the Issue's Comments (both files are in the Issue's **Files:**).
- Random sequences: a window with CoreGraphics id 0 is never listed (`RandomEvents.swift:1207`), so it goes gone at once. Invariant 13 (from Issue 01) must hold for provisional places at every step. The reboot assertion holds only because every random app has a bundle id (`:1007`).
- The Issue's `:437` is the name line of the reboot test; the whole test (`:435-487`) changes. `RelaunchTests` `:412` (the reboot rescue test) is not listed and its assertions are on windows, not places, so it should pass.
- The launch observation can be locked: `relaunch` captures at the drop with no `observe` guard and reads `observation.apps`, so the process check is valid then; the validity base is `observation.time` as for 01.
- Same-boot "process runs" needs the app in `observation.apps` with the pid and a start within 0.5 s, not `runningPIDs` (`:140-142` of `WorkspaceState+Observed.swift` uses `runningPIDs` for gone windows; the capture branch must not).

## Defaults taken

- A same-boot record with a start of 0 or a pid absent from `observation.apps` is "process gone", so a waiting place, as in 01.
- Place order at launch: drop, settle disk provisional places, set validity for everything, `observe`. `forgetPlacements(of:)` runs in every workspace on each deletion.
- The 30 s lives as a constant next to 01's 10 min in `WaitingPlace.swift`, with no setting.
- The spec's `RelaunchTests` `:412` mention (spec "Testing") is read as "check, change only if it sees a place".
