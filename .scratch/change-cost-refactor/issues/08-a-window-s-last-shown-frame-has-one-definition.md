# 08: A window's last shown frame has one definition

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** The visibility type gains one computed frame, the frame a window has on screen or last had before it was parked. The ten places in the reducer that write out the same two-case switch to get it read the property. koko behaves exactly as before.

**Order:** waits for `bug-audit-2026-11-30` Issue 09, which rewrites the copy in the cancel of a new workspace. Start it only after that Issue has merged. A relay-lite build that picks this Issue before then must refuse it (`refused: true`) and change nothing. Other pending Issues edit other parts of the same files. At the start commit, find the sites by the search in the criteria, not by the discovery's line numbers.

Source: [spec](../spec.md), M3. Discovery: [work/08/discovery.md](../work/08/discovery.md), which points at part (B) of Issue 07's. Review: [work/08/ticket-review.md](../work/08/ticket-review.md).
Decisions:
- The property is `package var lastShownFrame: Frame` on `Visibility`. Its doc comment says it is the frame of a shown window and the last shown frame of a parked one. A plain `frame` would read as the live frame of a window that may be parked.
- Only the pure copies move. Three sites look alike and differ, and stay as they are: the one that also returns whether the window is shown, the one that maps frames after a display change, and the tuple pattern in the desk re-assert.
- Two test files hold the same switch. They are tests and stay unchanged.

## Problem and evidence

At eb97bf0a there are exactly ten pure copies, all in the reducer's own folder and none in the drag code, the log line builders or the read model. One of them is in the reducer's `apply` (the landed-park case), which Issue 12 later moves. About 30 lines go. The review calls the risk close to none and the value small: if fewer agent runs are wanted, this is an Issue to drop, together with its number in Issue 12's `Blocked by`.

Multiple displays: nothing changes. The site that maps frames after a display change is one of the three left alone.

## Acceptance criteria

- [ ] **Unit test first:** a test for both cases of the new property, written first. It is red by not compiling until the property exists.
- [ ] **One definition:** `grep -rn 'case .parked(let lastShown): lastShown$' Sources` prints nothing (ten lines today). The three sites named above are unchanged.
- [ ] **Nothing changes:** every existing test is unchanged and green.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk.
- 2026-12-03: Ticket review applied: it waits for one outside Issue, not three (the other two edit other parts of the same files), it no longer depends on Issue 07, whose replay is gone, and the search and the property's name are fixed. The status is `ready-for-agent` with a gate in the Order line: relay treats every status except `resolved` and `wontfix` as to do, so `needs-triage` held nothing back.
