# Published ticket breakdown

Prepared with the explicitly invoked `to-tickets` skill. Each entry is a complete, independently verifiable behavior fix. No correctness dependency was established between these tickets; shared files require merge coordination, not invented blockers. The owner approved the breakdown on 2026-12-01. All 14 tickets are published locally with status `ready-for-agent`.

1. **[Preserve workspace membership until launch has a usable observation](issues/01-reliable-launch-observation.md)**
   - Blocked by: none.
   - Delivers: The owner gets the same memberships and placements after restarting during a locked or display-less session.
2. **[Finish restoring a saved desk when a reconnected monitor is classified late](issues/02-restore-late-classified-desk.md)**
   - Blocked by: none.
   - Delivers: A live monitor reconnection restores the saved desk even when the monitor name arrives in the next observation.
3. **[Delete only the variant that the owner confirmed](issues/03-confirm-variant-at-execution.md)**
   - Blocked by: none.
   - Delivers: Confirming deletion of Personal never deletes Production because another queued command shifted the variant list.
4. **[Keep app rules and display preferences with their workspace across interrupted renumbering](issues/04-durable-number-ownership.md)**
   - Blocked by: none.
   - Delivers: After a crash or write failure during a number exchange, app rules and preferred displays still belong to the original workspace.
5. **[Retry recovered apps before their waiting places expire](issues/05-retry-unanswered-apps.md)**
   - Blocked by: none.
   - Delivers: A reopened window rejoins its saved workspace after a temporary Accessibility timeout, even if its CoreGraphics ID stays unchanged.
6. **[Replace only the saved arrangement that the owner confirmed](issues/06-bind-arrangement-replace-target.md)**
   - Blocked by: none.
   - Delivers: A saved-arrangement replacement remains bound to the confirmed profile and connected combination until it executes.
7. **[Allow only one process to manage a workspace store](issues/07-single-storage-owner.md)**
   - Blocked by: none.
   - Delivers: Starting a SwiftPM copy before an installed or second development copy never creates two managers for the same desk.
8. **[Preserve unrelated display profiles when saving an appearance setting](issues/08-preserve-unedited-profile-data.md)**
   - Blocked by: none.
   - Delivers: Changing border width cannot erase intact display profiles because another profile contains a malformed rule.
9. **[Resume E2E recovery when the original backup manifest becomes readable](issues/09-recover-original-manifest.md)**
   - Blocked by: none.
   - Delivers: Restoring the original backup manifest lets the owner complete recovery and start a later E2E session.
10. **[Refuse E2E ownership and PASS when the native window inventory is unavailable](issues/10-fail-closed-window-inventory.md)**
   - Blocked by: none.
   - Delivers: A failed native window read never lets the suite acquire or close an owner window, or certify an unchecked desk.
11. **[Require verified protected-process identity before admitting E2E](issues/11-require-process-inventory.md)**
   - Blocked by: none.
   - Delivers: E2E cannot report that protected apps survived when their initial process identities were never read.
12. **[Publish official Nightlies only from main](issues/12-nightly-main-only.md)**
   - Blocked by: none.
   - Delivers: A manual CI run on a development branch cannot sign and publish that branch as the official Nightly of main.
13. **[Recover a window still observed parked when showing all or quitting](issues/13-recover-observed-parked-window.md)**
   - Blocked by: none.
   - Delivers: A window whose earlier restore failed gets another recovery attempt on explicit Show All or Quit.
14. **[Keep variant mirror ownership unconfirmed until its write is acknowledged](issues/14-mirror-owner-receipt.md)**
   - Blocked by: none.
   - Delivers: After failed mirror writes and a number exchange, an offline variant edit cannot silently replace another workspace’s layouts.
