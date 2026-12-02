# Published ticket breakdown

## Owner priority (2026-12-01)

The owner picked **01, 03, 11 and 12** to do next. At `b06c2ce9`, reviewers reran each reproduction, prototyped and discarded a fix, and independently reviewed each ticket. Tickets 01 and 03 also received a regression-risk review. The revised tickets have discovery notes for [01](work/01/discovery.md), [03](work/03/discovery.md), [11](work/11/discovery.md) and [12](work/12/discovery.md). Implementation of those four had yet to start. Tickets 11 and 12 touch only the E2E harness and can run in parallel with each other and with 01 or 03. The remaining tickets follow the order below.

The owner requested this execution order by practical exposure and plausibility, with unlikely combinations last. It replaces the original discovery order. This is a qualitative assessment of triggering conditions, not measured production incident rates. High impact alone does not imply high execution priority.

Commit `3c4a00f2` resolved [ticket 06](issues/06-nightly-main-only.md). The other 13 tickets are `ready-for-agent` and have no correctness blockers. Changes to shared files require merge coordination. Each ticket retains its original audit number for traceability.

1. **[Recover a window still observed parked when showing all or quitting](issues/01-recover-observed-parked-window.md)**
   - Original audit number: 13. Blocked by: none.
   - Why here: A temporary restore failure can leave a window inaccessible even after quitting.
   - Delivers: A window whose earlier restore failed gets another recovery attempt on explicit Show All or Quit.
2. **[Retry recovered apps before their waiting places expire](issues/02-retry-unanswered-apps.md)**
   - Original audit number: 05. Blocked by: none.
   - Why here: A slow reopening app can recover without Koko discovering its windows again.
   - Delivers: A reopened window rejoins its saved workspace after a temporary Accessibility timeout, even if its CoreGraphics ID stays unchanged.
3. **[Finish restoring a saved desk when a reconnected monitor is classified late](issues/03-restore-late-classified-desk.md)**
   - Original audit number: 02. Blocked by: none.
   - Why here: A live monitor reconnection can identify its name late and replace the saved desk.
   - Delivers: A live monitor reconnection restores the saved desk even when the monitor name arrives in the next observation.
4. **[Allow only one process to manage a workspace store](issues/04-single-storage-owner.md)**
   - Original audit number: 07. Blocked by: none.
   - Why here: Relevant when an unbundled development copy starts before the installed copy; lower priority if that launch pattern is never used.
   - Delivers: Starting a SwiftPM copy before an installed or second development copy never creates two managers for the same desk.
5. **[Preserve unrelated display profiles when saving an appearance setting](issues/05-preserve-unedited-profile-data.md)**
   - Original audit number: 08. Blocked by: none.
   - Why here: A malformed manually edited rule plus an ordinary appearance save can erase otherwise valid profiles.
   - Delivers: Changing border width cannot erase intact display profiles because another profile contains a malformed rule.
6. **[Publish official Nightlies only from main](issues/06-nightly-main-only.md)**
   - Original audit number: 12. Blocked by: none.
   - Why here: A maintainer can select the wrong branch during manual publication without any platform fault.
   - Delivers: A manual CI run on a development branch cannot sign and publish that branch as the official Nightly of main.
7. **[Preserve workspace membership until launch has a usable observation](issues/07-reliable-launch-observation.md)**
   - Original audit number: 01. Blocked by: none.
   - Why here: Requires restart during lock or a display-less transition together with a successful but incomplete inventory; hardware occurrence was not measured.
   - Delivers: The owner gets the same memberships and placements after restarting during a locked or display-less session.
8. **[Replace only the saved arrangement that the owner confirmed](issues/08-bind-arrangement-replace-target.md)**
   - Original audit number: 06. Blocked by: none.
   - Why here: Requires a profile or combination change queued between confirmation and replacement.
   - Delivers: A saved-arrangement replacement remains bound to the confirmed profile and connected combination until it executes.
9. **[Delete only the variant that the owner confirmed](issues/09-confirm-variant-at-execution.md)**
   - Original audit number: 03. Blocked by: none.
   - Why here: Requires overlapping deletions to shift the confirmed variant index before execution.
   - Delivers: Confirming deletion of Personal never deletes Production because another queued command shifted the variant list.
10. **[Keep app rules and display preferences with their workspace across interrupted renumbering](issues/10-durable-number-ownership.md)**
   - Original audit number: 04. Blocked by: none.
   - Why here: Requires interruption during renumbering between the two durable writes.
   - Delivers: After a crash or write failure during a number exchange, app rules and preferred displays still belong to the original workspace.
11. **[Refuse E2E ownership and PASS when the native window inventory is unavailable](issues/11-fail-closed-window-inventory.md)**
   - Original audit number: 10. Blocked by: none.
   - Why here: The demonstrated owner-window closure needs inventory failure, an old matching marker window and the specific new-window identification timing.
   - Delivers: A failed native window read never lets the suite acquire or close an owner window, or certify an unchecked desk.
12. **[Require verified protected-process identity before admitting E2E](issues/12-require-process-inventory.md)**
   - Original audit number: 11. Blocked by: none.
   - Why here: Requires failed process inventory; the demonstrated consequence is unreliable E2E certification.
   - Delivers: E2E cannot report that protected apps survived when their initial process identities were never read.
13. **[Resume E2E recovery when the original backup manifest becomes readable](issues/13-recover-original-manifest.md)**
   - Original audit number: 09. Blocked by: none.
   - Why here: Requires interrupted-run recovery, an unavailable manifest on the first attempt, and its later restoration.
   - Delivers: Restoring the original backup manifest lets the owner complete recovery and start a later E2E session.
14. **[Keep variant mirror ownership unconfirmed until its write is acknowledged](issues/14-mirror-owner-receipt.md)**
   - Original audit number: 14. Blocked by: none.
   - Why here: Requires failed mirror writes, a number exchange, equal definitions and a later offline edit.
   - Delivers: After failed mirror writes and a number exchange, an offline variant edit cannot silently replace another workspace’s layouts.
