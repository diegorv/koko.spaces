# 09: The scored one-to-one assignment

**What to build:** Issue 02's pure matcher (Sources/KokoCore/Workspace/FingerprintMatch.swift, the name Issue 02 gives it) becomes the scored one-to-one assignment the spec describes, and Issue 02's new-window fill also matches by document ([spec](../spec.md), Implementation Decisions, the re-matching bullet and the "A new window fills a missing member only if..." bullet). Relaunch does not call it yet; 03 does.

- **Inputs, per bundle id.**
  - Remembered windows: tracked records and missing members (their `Member.fingerprint` snapshot, from Issue 01 and 08).
  - Observed windows: the candidates the caller passes. In `observe` these are Issue 02's newcomers; at relaunch, 03 says which.
  - For a tracked record, frame and creation order are derived as 08 says: its last frame (`.shown(frame:)` or `.parked(lastShown:)`) as fractions of the visible frame of its display (`TrackedWindow.display`), and its rank by ascending `binding.windowID` among the records of its bundle id. For a missing member, both come from its snapshot (08). For an observed window: its frame as fractions of the visible frame of the observed display that holds its centre, and its rank by ascending `windowID` among that bundle id's observed windows. Fractions are computed with `ZoneGeometry.fraction(of:in:)` (Sources/KokoCore/Zones/ZoneGeometry+Fraction.swift:8-15), as 08 stores them.
  - A side with no frame (no display holds its centre, the display is unknown, or a snapshot has none) has no frame evidence; a side with no rank has no rank difference to compare.
- **Evidence for a pair, strongest first:**
  1. the same document (both non-nil);
  2. the same exact title (both non-nil and non-empty);
  3. the same normalized title (`TitleNormalization.normalized`, 08; both non-nil);
  4. the same display id and a frame distance of at most `frameMatchTolerance` (0.03), where the distance is the largest absolute difference among the four fractions x, y, w and h;
  5. creation order: any remaining pair of that bundle id.

  Subrole: a pair whose subroles are both known and differ never pairs, at any level (Q7). Evidence 4 and 5 may pair any remaining pair, titles both known and different included (Q5).
- **Assignment.** Greedy: repeatedly take the unpaired pair with the strongest evidence. Ties go to the smaller frame distance (a pair without one counts as farther than any pair with one), then the smaller difference in creation rank (a pair without one last), then the remembered side in the order Issue 02 fixes for missing members (records before members; among members, Issue 02's rule, then the lowest member id; among records, the lowest window key), then the lowest observed window id. Each remembered window and each observed window is in at most one pair. A pair made on evidence 4 or 5 is **guessed**. The result lists the pairs, each with its evidence level and whether it is guessed, plus the unpaired windows on both sides. Where and how a guessed mark is kept in the state is 03's (its Q4).
- **Live binding stays outside.** The spec's first step, live binding, is relaunch's `isLive` (Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:37-42). A record matched that way is never passed in.
- **Issue 02's fill in `observe`** pairs a new window with a missing member on evidence 1 or 2 only (exact title came with Issue 02; document comes now). Evidence 3 to 5 never fill in `observe` (spec: "only if it matches by document or title"): the fill counts the exact title only, never the normalized title (Q8). Everything else about the fill is Issue 02's: a filled member of the active workspace is restored, and one of a workspace that is not active is parked.
- `frameMatchTolerance` is a named constant next to `processStartTolerance` (WorkspaceState+Relaunch.swift:4): a tuning value, and a guess until the release gate.

**Files:** Sources/KokoCore/Workspace/FingerprintMatch.swift, Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Tests/KokoCoreTests/FingerprintMatchTests.swift, Tests/KokoCoreTests/FillMissingMemberTests.swift

**Files, in detail:**
- Sources/KokoCore/Workspace/FingerprintMatch.swift (Issue 02's matcher)
- Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift (the constant only)
- Sources/KokoCore/Workspace/WorkspaceState+Observed.swift (the fill, only where Issue 02 put the call)
- Tests/KokoCoreTests/FingerprintMatchTests.swift
- Tests/KokoCoreTests/FillMissingMemberTests.swift (Issue 02's file; the document case)

**Blocked by:** 02, 08

**Status:** ready-for-agent

**Notes:**

- Accepted with Q5 (a): after a reboot a "Mail" window can take the place of a "Docs" record by frame or creation order and, in a workspace that is not active, be parked (Issue 03, Q9). The other way was frame and creation order only when at least one side has no title.
- Accepted with Q8 (a): a mail window whose title went from "(3) Inbox" to "(4) Inbox" while its app was closed does not fill in `observe`. The other way was counting the normalized title too.
- E16: MVP 04 Issue 03 restates this one-to-one assignment for shared windows. Nothing here prepares for that.
- The assignment is per bundle id and pools every pid of the bundle id, so two Chrome processes, or an app relaunched with a new pid, compare as one app.
- Fractions of the visible frame, as 08 stores them (`ZoneRect` and `FractionRect` mean the same, ZoneRect.swift:3, FractionRect.swift:3-4).
- Display ids are a CoreGraphics UUID plus an index (Sources/KokoCore/Displays/DisplayID.swift:1-7), which survives replugs. That it is the same after a reboot is from memory, not checked; if it is not, evidence 4 never holds after a reboot and creation order decides.
- **Test first**: run the tests and see them fail before the change. Issue 02's matcher tests stay unchanged where their rows still hold. A row that pins "observation order" or "lowest member id first", where the scored order now decides, is an existing test that changes: stop and ask, naming the row.

**Rules:** SW-20, SW-23, SW-43.

- [ ] Table tests (`@Test(arguments:)`), one row per evidence level, each pairing the expected window: a document beats an exact title, an exact title beats a normalized title, a normalized title beats a frame, a frame beats creation order.
- [ ] Two untitled windows of one app pair with two untitled records by frame, guessed. With their frames more than 3 % apart, they pair by creation order, guessed.
- [ ] A frame within 3 % on another display id is no frame evidence.
- [ ] Three remembered windows and two observed ones leave the remembered window with the weakest evidence unpaired; two remembered and three observed leave one observed window unpaired.
- [ ] A row: two windows whose titles are both known and differ, on the same display with frames within 3 %, pair by frame, guessed. A row: a pair with the same exact title whose subroles are both known and differ (a dialog and a standard window) does not pair; with one subrole unknown, it pairs.
- [ ] A reducer test: a new window with the same document as a missing member of the active workspace, and another title, fills it in `observe` and returns the restore Issue 02's fill returns; a new window that matches only by frame does not fill and joins the active workspace; a new window whose title differs from the member's exactly but normalizes the same ("(4) Inbox" for "(3) Inbox") does not fill and joins the active workspace.
- [ ] Invariants hold after every step of the reducer tests (SW-23).
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: the owner chose the full split (15 Issues). This Issue is the scored assignment split out of the original Issue 03; it extends Issue 02's matcher, so it is blocked by 02 and 08.
- 2026-11-19, triage: a new window that matches a missing member of a workspace that is not active becomes that member and is parked (owner's decision on Issue 02). A fill by document follows the same rule; this Issue builds no new path for it.
- 2026-11-20, owner: Q5 (a), frame and creation order may pair any remaining pair, titles known and different included.
- 2026-11-20, owner: Q7 (a), as in 08: a pair whose subroles are both known and differ never pairs.
- 2026-11-20, owner: Q8 (a), the fill in `observe` counts exact title only, not the normalized title.
