# Review: 08, a window's last shown frame has one definition

Read at 5e9bd80e (`Sources/` and `Tests/` are unchanged since eb97bf0a). Nothing was built or run. The facts are in part (B) of `work/07/discovery.md`.

**Verdict: ready after fixes.** The facts are right. The wait list is both too broad and incomplete, and the search criterion is open. The Issue is worth doing only if it stays this small: ten four-line switches become ten reads, about 30 lines go, and the risk is close to none. If the owner wants fewer agent runs, drop it instead, and remove 08 from Issue 12's `Blocked by`. Nothing else depends on it.

## Major

**M1. Only one of the three waits edits a copy, and the rule behind the list would also name two Issues it leaves out.**
- `bug-audit-2026-11-30` 09 rewrites `cancelNewWorkspace` (`Switch.swift:250-279`), which holds the copy at `:259-263`. The spec's Out of Scope says 09 rewrites that member loop. This wait is right.
- log-architecture 02 edits `Handle.swift:23-25` and `Membership.swift:120-123` (its Issue, lines 14-15). Those are not the copies at `Handle.swift:86-89` or `Membership.swift:52-55`.
- log-architecture 03 edits `Handle.swift:71-74` and `Observed.swift:58, :145, :332`. Those are not `Observed.swift:238-241` or `Fill.swift:256-259`.
- Hunks that far apart in the same file merge without conflict.
- By the Issue's own rule ("edit the reducer files that hold these sites"), it would also have to wait for `bug-audit-2026-12-01` 01 (`Handle.swift:47-49`, `refresh` in `Observed.swift`, `ShowAll.swift`) and 03 (`Observed.swift`), both ready-for-agent.

Replace the **Order** line with:
> **Order:** waits for `bug-audit-2026-11-30` Issue 09, which rewrites the copy in `cancelNewWorkspace`. Other pending Issues edit other hunks of the same files. At the start commit, find the sites by the search in the criteria, not by these line numbers.

Change `**Blocked by:** 07` to `none` if Issue 07 drops the replay (07 review, M1). The replay is the only reason for that dependency.

## Minor

**m1. "A search for the two-case switch finds only the three sites" names no search.** No single pattern matches all three different sites:
- `Switch.swift:333` is a tuple pattern.
- `DisplayChange.swift:132-136` is a switch statement that writes.
- `Send.swift:140-143` returns a pair.

`grep -rn 'case .parked(let lastShown): lastShown$' Sources` prints exactly the ten copies today. Replace the criterion with:
> - [ ] **One definition:** `grep -rn 'case .parked(let lastShown): lastShown$' Sources` prints nothing. The `(frame, isShown)` switch in `WorkspaceState+Send.swift`, the mapping switch in `WorkspaceState+DisplayChange.swift` and `assertDesk`'s tuple pattern are unchanged.

**m2. The identifier is not pinned.** "The glossary's term, last shown frame" could become `lastShown` (the case label) or `lastShownFrame`. Two agents would differ. GLOSSARY.md:194-195 also defines the term for a parked window only, while the property answers for a shown one too. Add to Decisions:
> - The property is `package var lastShownFrame: Frame` on `Visibility`, in `Visibility.swift`. Its doc comment says it is the frame of a shown window and the last shown frame of a parked one.

## Nit

- "Seen failing" means it does not compile before the property exists. Say so, so that a compile error counts as red.
- Two test files hold the same switch (`AccordionZoneTests.swift:107`, `GiveBackTests.swift:86`). "Every existing test unchanged" keeps them. Say so, so that the agent does not touch them.
- Issue 12 moves the `parkLanded` copy (`Handle.swift:86-89`). With 08 first, 12 moves one line. The order is fine.

## Verified by reading, and not

These ten copies are pure, at the listed lines: `Observed.swift:238-241`, `Delete.swift:68-71`, `Variants.swift:77-80`, `WaitingPlaces.swift:12-16`, `Fill.swift:256-259`, `Switch.swift:260-263` and `:383-386`, `DisplayChange.swift:173-176`, `Membership.swift:52-55`, `Handle.swift:86-89`. The three differing sites are as the discovery says. I searched `Sources/` and found no copy outside `Sources/KokoCore/Workspace/`. `Visibility` has no such property today (`Visibility.swift:1-6`). I read the other Issues' text for the lines they edit. I did not apply their diffs.
