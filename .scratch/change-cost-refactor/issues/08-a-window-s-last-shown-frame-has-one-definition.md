# 08: A window's last shown frame has one definition

**Status:** needs-triage
**Blocked by:** 07

**What to build:** The visibility type gains one computed frame, the frame a window has on screen or last had before it was parked. The ten places in the reducer that write out the same two-case switch to get it read the property. koko behaves exactly as before.

**Order:** waits for `log-architecture-2026-12-03` Issues 02 and 03 and `bug-audit-2026-11-30` Issue 09, which edit the reducer files that hold these sites. The status moves to `ready-for-agent` when they are resolved. Re-read every site at that commit.

Source: [spec](../spec.md), M3. Discovery: [work/08/discovery.md](../work/08/discovery.md), which points at part (B) of Issue 07's.
Decisions:
- The name is the glossary's term, last shown frame. A plain `frame` would read as the live frame of a window that may be parked.
- Only the pure copies move. Three sites look alike and differ (one wants the frame only when shown; two do more in each branch); they stay as they are.

## Problem and evidence

At eb97bf0a the discovery found exactly ten pure copies, all in the reducer's own folder and none in the drag code, the log line builders or the read model. One of them is in the reducer's `apply` (the landed-park case), which Issue 12 later moves.

## Acceptance criteria

- [ ] **Unit test first:** a test for both cases of the new property, written first and seen failing.
- [ ] **One definition:** the ten sites read the property. A search for the two-case switch finds only the three sites named in the discovery as different.
- [ ] **Nothing changes:** Issue 07's replay and every existing test are unchanged and green.

## Comments

- 2026-12-03: Filed from the spec as `needs-triage` only because it waits for Issues outside this folder, which relay's `Blocked by` cannot name. No `E2E:` line: nothing changes on the desk.
