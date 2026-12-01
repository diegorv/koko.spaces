# 15. Waiting places live beside members

Status: accepted, 2026-11-30. Supersedes the "one encoding" of a missing app (the glossary's former **Missing app** entry, `Sources/KokoCore/Workspace/Member.swift:6-9`) and the fingerprint part of [ADR-0004](0004-private-axuielementgetwindow-for-identity.md) ("a fingerprint is kept for re-matching after an app or the Mac restarts"). Amends what an empty workspace is in [ADR-0010](0010-a-workspace-per-display.md), [ADR-0011](0011-a-workspace-may-prefer-a-display.md) (its 2026-11-28 amendment) and [ADR-0014](0014-move-hides-swap-is-explicit.md).

## Context

The apps-come-back feature (`.scratch/archived/apps-come-back/spec.md`) has koko remember where each window of an app was when the app's process ended, so a window of the app's next process can go back there. The glossary and the code had already reserved an encoding for it since MVP 01:
- a **missing app** was a member with no window and a fingerprint snapshot;
- `Member.window` is optional, with the comment "Nil is the one encoding of a missing app";
- `Member.fingerprint` and `Workspace.closedAppPolicy` exist.

Nothing ever wrote `window = nil`, nothing read the policy, and invariant 2 still reports a windowless member as a violation (`WorkspaceState+Invariants.swift:39-42`).

A windowless member would touch everything that reads members:
- invariants 2 and 3 (every member points at a tracked window and has a placement);
- placement remapping and `everyMemberPlaced`;
- the Settings rows, the status menu, the bar and `koko state`, which all assume a member has a window.

`Workspace` has no lenient decoder (`Workspace.swift:27-29`), so a new required key there would send every existing state.json to `.bad`. Placements already have a home for a member that is away: an arrangement's `remembered`, used by crossings, which `remember` and `recall` fill and empty in every variant and display configuration (`Workspace.swift:70-100`). Display changes, zone edits, variants matched by name and saved-arrangement restores already carry it along.

## Decision

- **A waiting place** is a record in a top-level list beside the members, `WorkspaceState.waitingPlaces`, decoded with `decodeIfPresent` as `savedArrangements` is (`WorkspaceState.swift:207-209`), element by element, so a malformed place is dropped and the rest kept. It holds:
  - the member id;
  - the app;
  - the owner workspace;
  - the process that owned the window;
  - the last shown frame and display;
  - the last title;
  - a provisional flag.

  It is not a member.
- **Its placements stay in the owner workspace's `remembered`.** `remember(member)` moves them there when the place is captured, and `recall(member)` gives them back when a window fills it. The record holds no placement of its own.
- **A member always has a window.**
  - `Member.window` becomes non-optional and `Member.fingerprint` goes.
  - `ClosedAppPolicy` and `Workspace.closedAppPolicy` go.
  - The old "missing app" wording goes from the code, the specs and the glossary.
  - `TrackedWindow.fingerprint` stays (app and last title).
- **Invariant 13:**
  - a place, waiting or provisional, names an existing workspace;
  - its member id is no workspace's member and no other place's;
  - every id in the `remembered` of a workspace's arrangements (every variant and configuration) is a member or a place's member. Saved arrangements are not checked: they keep ids that have left, by design.

  Every path that drops a place forgets its placements in every workspace.
- **A workspace with a place, waiting or provisional, is not empty.** Wherever emptiness picks what a display shows (ADR-0010's survivor takeover and filler workspace, ADR-0011's 2026-11-28 amendment, ADR-0014's display a move leaves), "empty" means no members and no places. After a reboot capture empties every workspace before the first observation, and a display that arrives late at login would otherwise take a workspace whose windows are about to come back.
- `Workspace` keeps writing the constant `"closedAppPolicy": "showMissing"`, ignored on decode, so an older build can still read the file. It can go in a later release.
- No state.json schema bump (it stays 6). Times that drive a place (its validity, the restore burst) are transient, because observation time restarts with every Engine run.

## Consequences

- The rules of invariants 2, 3, 11 and 12, the variant, display-change and zone-edit code, and everything that lists members stay as they are. Invariant 2 loses only its branch for a member with no window, and invariant 11's doc adds that `remembered` holds waiting places' placements. A place shows only where the spec adds it: `koko state`'s `workspaces[].waiting` (read model 11), the Workspaces page's "N waiting", the fill's HUD line, the emptiness checks that pick what a display shows, the arrangement save (the quit's save included), which copies each place's placement, and `appRulesFromDesk`, where a place adds its workspace to its app's set.
- A place keeps no crossing memories of other workspaces. A window that comes back loses its spot in workspaces it had crossed out of.
- A saved arrangement records a place's placement only because `saveArrangement` copies it in from `remembered`. A restore then finds it once the member id is reused by a fill.
- An older koko build ignores `waitingPlaces` and drops it when it writes. Without the constant `closedAppPolicy` it could not read the file at all (its `Workspace` keys are explicit) and would set state.json aside as `.bad`, losing every workspace.
- A later "open the app for its place" feature (D4, out of scope) has a record to point at without a member to fake.
- The glossary's **Missing app**, **Closed-app policy**, **Claim** and **Guessed** entries go. **Waiting place**, **Provisional place**, **Restore burst**, **Fill** and **Give-back** take their place, **Member**, **Fingerprint** and **Re-match** are rewritten, and **App rule**, **Seat** and **Workspace move** gain a clause.
- The old plan's Issue 01 (`.scratch/archived/mvp-02-apps-come-back/issues/01-closed-apps-stay-as-missing-members.md`) is replaced. Its relaxed invariants 2 and 3 are not adopted.
