# MVP 02: Apps that come back

Status: needs-triage

Thin on purpose: this gets detailed only after MVP 01 is in daily use. Builds on the MVP 01 model without reshaping it: a missing app is already encoded as a member with no window and a fingerprint snapshot, and `closedAppPolicy` starts to act. A tag `[OQ-n]` points to decision n in the open-questions decision record (`docs/decisions/open-questions.md`). The ids E1-E22 name the owner's answers in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/plan-2026-11-19/owner-decisions.md`, "plan Qn" names question n in section 10 of `plan.md` in the same folder, and "roadmap decision n" names answer n in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/roadmap-review-2026-11-19/owner-decisions.md` (both outside this repository, on the owner's machine).

## Problem Statement

In MVP 01 a workspace forgets a window the moment its app closes, and after the Mac restarts every window lands in the active workspace. A workspace the user built ("Chrome left, kitty right, Slack in the corner") does not survive quitting Chrome or a reboot, so the user rebuilds it by hand.

## Solution

A zone remembers which app belongs in it. When an app quits, its member stays as a missing app (by default), and the next matching window fills its place. When the user enters a workspace with missing apps, a discreet HUD offers to open them. In build mode, each zone gets a "+" to pick an app or a running window and have koko open or place it there. After apps or the Mac restart, windows are re-matched to their workspaces by fingerprint.

## User Stories

1. As the user, I want a workspace to remember "the Chrome goes here" when Chrome quits, so that the workspace keeps its shape. [UX-9]
2. As the user, I want a per-workspace closed-app policy with show as missing (the default), reopen automatically, or forget, set from the build-mode panel, so that each workspace behaves the way I use it. [UX-9] [UX-11]
3. As the user, on entering a workspace with missing apps (policy: show), I want a HUD such as "Chrome and Slack missing — Open" that fades after a few seconds, so that I am reminded without being interrupted. [UX-17]
4. As the user, I want clicking Open on that HUD to launch the apps and fit their windows into their zones, so that the workspace is back in one click. [UX-17]
5. As the user, with the policy set to reopen, I want missing apps launched automatically when I enter the workspace, so that the workspace assembles itself. [UX-9]
6. As the user, I want a new window of a missing app to fill the waiting zone instead of landing where macOS put it, so that reopening an app restores the arrangement. [UX-16]
7. As the user, I want a "+" on each zone in build mode that lists apps (running and installed) and running windows, so that I can fill a zone without dragging. [UX-12]
8. As the user, when I pick a running window that belongs to another workspace, I want it moved here by default, so that bringing windows over is one click. [UX-13]
9. As the user, I want an ✕ on each member in build mode: on a missing app it forgets the app; on a window whose only workspace is this one it is disabled, with the hint "Send it with ⌃⌥⌘⇧1–9", so that I can clean up a workspace in place without ever stranding a window. [UX-14] [OQ-9]
10. As the user, after an app restarts or the Mac reboots, I want windows matched back to their workspaces by app and title, so that a reboot does not scramble my workspaces. [Phase]
11. As the user, I want ambiguous matches (two untitled windows of one app) to be guessed by frame and age rather than refused, so that most windows land right and the rest are easy to fix. [BRIEF-5]
12. As the user, I want koko to launch apps without stealing focus and to settle each new window into its zone once it stops moving, so that the jump is as small as possible. [BRIEF]

## Implementation Decisions

- A member whose app quits keeps `app` and a fingerprint snapshot, with `window = nil`, unless the policy is forget. A window closed while its app still runs is forgotten, as in MVP 01 (roadmap decision 5). That holds for the last window of an app that keeps running too: only a real quit makes a missing member (owner, 2026-11-19 triage). Deleting a workspace drops its missing members with it, and so does cancelling a new workspace (owner, 2026-11-19 triage). This is the only encoding of a missing app; a tracked window always has a live binding. The MVP 01 invariant "every member points at a tracked window" becomes "every member with a window points at a tracked window".
- A window moved onto another display (seen there by `observe`) or dropped there (the drop rule) also becomes a missing member (E15), in an Issue of its own (Issue 06, roadmap decision 6b). This lasts until MVP 03 Issue 01 lets windows on every display be members. It applies only under show and reopen; under forget the window is forgotten as today (owner, 2026-11-19 triage). The member keeps the window's last live binding as a marker, so the window is matched exactly when it comes back to the main display (owner, 2026-11-19 triage). While its app runs, such a member is kept out of the HUD and out of reopen launches (roadmap decision 6a, Issue 15). Relaunch keeps forgetting unmatched records until Issue 03.
- The fingerprint grows: AX document, normalized title (browser suffixes and counters removed by a tested pure function), subrole, creation order among the app's windows, and the frame as fractions of its display. It is updated debounced, never from an empty title and never while the session is locked.
- Re-matching is a scored one-to-one assignment per bundle id: live binding first, then document, exact title, normalized title, nearest frame within about 3 %, then creation order. Results from the last two steps are marked guessed. Unmatched members stay missing and are never deleted by a failed match; after a reboot, an unmatched record of a workspace whose policy is forget is forgotten, as a quit is there (Issue 03; owner, 2026-11-20). The one-to-one assignment gives way to MVP 04's sharing (E16): MVP 04 Issue 03 restates the re-match for a window that is a member of several workspaces.
- A new window fills a missing member only if it matches by document or exact title, never by the normalized title (exact title from Issue 02; document from Issue 09; owner, 2026-11-20), or if koko launched the app for that member (a pending launch claim, Issue 10). Otherwise it joins the active workspace as in MVP 01. A window that fills a missing member of a workspace that is not active becomes that member and is parked, a window dragged back from another display included (owner, 2026-11-19 triage).
- Launching is a pure planner in the core (a launch effect per app, with a claim per member; Issue 04). The Engine launches the app with `activates = false`; its window is seen by the usual scans, which an AX observer asks for, with polling as a fallback. A second request queues; it is never refused (Issue 11). The core places the launched window (E17: option C, chosen after mvp-01-hardening #06, roadmap decision 8): the reducer binds the new window to the claim in an observation and, after a settle delay (starting at 0.35 s), returns a `restore` Effect, carried out after the state write like every other move (ADR-0002), with one re-check (Issue 10). The Engine owns the settle, re-check and give-up (about 20 s) timers (Issue 11). A claim is transient: kept out of `state.json` like `drag`, so a relaunch starts with none (plan Q2; owner, 2026-11-19 triage). While a claim for an app is alive, that app's activations switch no workspace, bring nothing in and focus no sibling, and koko gives the focus back to the active workspace's focused window; the claim lives until `launchFinished` or the give-up, and a window bound for a workspace that is not active is parked (owner, 2026-11-19 triage).
- ✕ [OQ-9]: on a missing app it forgets the member; on a window it is disabled while this is the window's only workspace, which in MVP 02 is always the case. It never makes a window unmanaged. In MVP 04 the ✕ unshares a shared window.
- New effects (several names are working names): `launch(BundleID)` and the HUD offer `offer(.missingApps(workspace:apps:))`, with an Open action (Issue 04); `awaitSettle(MemberID)` and `awaitRecheck(MemberID)` (Issue 10). New events: the closed-app policy event (Issue 01); `openMissingApps(WorkspaceID)`, `launchFailed(BundleID)` and `launchGaveUp(BundleID)` (Issue 04); the place event that puts a tracked window in a zone, working name `place(window:workspace:zone:)` (Issue 05, which settles whether it is `zoneFilled(from:)` or replaces it); `launchedWindowSettled(MemberID)` and `launchFinished(MemberID)` (Issue 10); `memberRemoved(WorkspaceID, MemberID)` (Issue 13); `pickApp(BundleID, workspace:zone:)` (Issue 14). A switch's batch may carry one HUD offer, after its restores, parks and focus; the offer is a structured effect case, not a wider `announce(String)`, the platform writes the app names, and a click on Open sends an event that the reducer re-checks (plan Q4; owner, 2026-11-19 triage). MVP 03 Issue 04's "Arrange" HUD reuses Issue 04's offer effect case and Issue 12's HUD seam, a message with one action (#04 and #12).
- MVP 01 runtime-state files already carry `closedAppPolicy` (default show as missing) and decode unchanged. A migration step (SW-35) is needed only if a persisted type gains a non-optional field; Issue 08 adds its fingerprint fields as optionals, so it needs none.

## Testing Decisions

- The seams stay those of MVP 01: the reducer (`handle(_:)`) with invariants after every step, and the Engine with fakes. Tests assert what the user would see (state, effects, view models), never private helpers.
- Reducer tests cover the closed-app policy, missing members, filling a waiting zone, claims, re-matching and ✕. Title normalization and the re-match scoring are table tests (`@Test(arguments:)`).
- Engine tests use a fake app launcher and an injected clock for the settle delay, the single re-check, the give-up and the queue.
- The existing random runs, which already generate quits, relaunches and reboots, keep passing under the updated invariants. `RandomSequenceTests` asserts `kept == 0` after a reboot ("a window record survived a reboot"), which pins MVP 01's forget-on-reboot; changing it needs the owner's approval (Issue 03).
- Prior art: the MVP 01 reducer and Engine suites and the codec migration tests.

## Out of Scope

Restoring documents, URLs or arguments per window; Chrome profile awareness; per-app home workspaces; anything from MVP 03 to 05.

## Release gate

MVP 02 is released when the human has worked through this list on an installed build and the main session has recorded the result as a feature-level Log line in the ledger. No Issue lists these items.

1. Quit Chrome and reopen it: its window comes back to its zone.
2. Reboot: windows are re-matched to their workspaces; guessed matches are the exception.
3. Enter a workspace with missing apps: the HUD appears, and Open launches them into their zones. Set a workspace to reopen and enter it: the apps launch by themselves.
4. Fill a zone with "+", both with an app and with a running window of another workspace.
5. ✕ forgets a missing app; on a window it is disabled with the "Send it with ⌃⌥⌘⇧1–9" hint.
6. A launched app does not steal focus, and its window's jump into the zone is small.

## Further Notes

- The ticket list is a sketch for triage; it gets detailed once MVP 01 has been lived with.
- Cross-feature prerequisites are written on `**Also needs (other feature):**` lines, which relay-lite does not read; the main session gates them by hand.
- The template-with-apps slice (`.scratch/archive/mvp-02-templates-with-apps/`) comes right after this phase (roadmap decisions 9b and 9-order). Applying a template from the build-mode picker gives its closed apps the workspace's closed-app policy, through this phase's HUD (show) and launch planner (reopen) (roadmap decision 1), and places open windows through Issue 05's place event.
