# Issue 06 discovery: a window that fills a place and vanishes during its app's start gives the place back

Re-checked against 249c97b8 (after 01, 03, 04 and 08). 04's fill runs in `apply` (`WorkspaceState+Observed.swift:355`), after the gone loop (`:316-318`), so a returned place is visible to the match; nothing moves out of `decide`. Arrivals count in `decide` (`followRestoreBursts`, `:240-244`), while a gone filled window is still tracked.

## Files that change

- `WaitingPlace.swift:52-63`: `PlaceClock` gains `filled: [WindowKey: FilledPlace]` (the place record and its `validUntil`). `persistedPart` already zeroes the whole clock (`RuntimeStateChange.swift:35`), so `WorkspaceState.swift` and `RuntimeStateChange.swift` do not change.
- `RestoreBursts.swift` (03's type, outside **Files:**, added): `lastDepartureAt` (the last held departure per process) and `joined` (per process, the windows that joined without a place, with the workspace each joined); `isOpen`/`arrive` gain `isHeld`; the end is the latest of start + burst, last arrival + gap, last departure + gap; `prune` drops both by running pid. `persistedPart` zeroes the whole struct already.
- `WorkspaceState+Fill.swift`: `fillPlaces` (`:70-113`) keeps the copy before `removePlace` (`:106`); one `isRestoreBurstOpen(_:at:)` that adds the held term (a tracked window with a copy entry, of that process, before the entry's validity) for the gate and `followRestoreBursts`; `Fill.newcomer` becomes optional; the move of the extended give-back (`moveIntoReturnedPlaces`).
- `WorkspaceState+WaitingPlaces.swift`: `capturePlace` (`:10-42`) splits its forget step into a private `release`; `leavePlace` (`:80-91`) gains the give-back branch first (copy entry, process alive, burst open, still the member of the copied workspace), records the departure, drops the entry, returns the place given back.
- `WorkspaceState+Membership.swift:19-34`: `joinWorkspace` records a placeless join in its process's burst (a process with a started burst only); the member + placement lines are shared with the move, which keeps the window key.
- `WorkspaceState+Observed.swift`: the gone loop collects the returned places; after the button guard, the moves run before `fillPlaces`; moved windows join `assertDesk`'s `restoringShown` and the fill line.
- `Tests/KokoCoreTests/GiveBackTests.swift` (new); docs as the Issue's Docs note says (`docs/spec/windows-come-and-go.md`, ADR-0016 `:19`, `:24`, `GLOSSARY.md` **Fill**, **Give-back**).

## Plan

1. GiveBackTests red for each checkbox (the copy, give-back, Capture fall-throughs, held burst, Bound, picker, move exclusions, accepted cost, not encoded). Commit.
2. Copy + held burst + departure (RestoreBursts, Fill). Commit.
3. Give-back in `leavePlace`. Commit.
4. Placeless joins + moves (Membership, Fill, Observed). Commit.
5. Docs; targeted checks (typecheck, lint, GiveBackTests, FillWhileRunning, FillAtLaunch, Seats, WaitingPlace, ProvisionalPlace, RuntimeStateCodec, Observed, Relaunch tests). Commit.

## Prior art

`FillWhileRunningTests` (`observe` with `time`, `chromes`, quiet rule `:499-525`), `SeatsTests.swift:255-285` (launch panel 800 × 500 vs 586 × 488), `FillAtLaunchTests.swift:36-50` (`relaunch`), `RuntimeStateCodecTests.swift:175-181`.

## Risks

- A give-back must not use `forgetWindow` then `remember`: `release` remembers before forgetting the other workspaces (01's capture order).
- "A window that joined before this burst" can only be one that joined while its process had no burst (a first launch's windows); a burst never reopens, so every placeless join after its start is inside it.

## Defaults taken

- Moves run with the fills, after the left-button guard and under the fill gate's view and name-prompt check; a give-back seen with the button down returns the place and moves nothing (the window stays where it joined).
- A departure counts only before its copy's validity; a moved window's copy carries the returned place's validity.
- The copy entry goes whenever its window leaves a place (give-back or Capture); entries of windows forgotten otherwise are stale and hold nothing.
