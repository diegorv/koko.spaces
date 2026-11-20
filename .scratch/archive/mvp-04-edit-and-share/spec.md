# MVP 04: Edit and share

Status: needs-triage

Thin on purpose: this gets detailed after MVP 01 to 03 are in daily use. A tag `[OQ-n]` points to decision n in the open-questions decision record (`docs/decisions/open-questions.md`).

## Problem Statement

Built-in templates cover common cases, but the user validated drawing their own zone layouts in the proof of concept. Some windows (a chat app, a music player, a reference browser) belong in more than one workspace, which MVP 01 to 03 do not allow. A zone holding several overlapping windows shows only the front one, and reaching the others takes ⌘Tab.

## Solution

A visual zone layout editor, trimmed from Plonk's full-screen editor, edits the active workspace's zone layout on one display, live. A window can be shared into another workspace, with its own placement there. A hotkey cycles the windows that share a zone.

## User Stories

1. As the user, I want to open a full-screen editor from build mode that draws the current zone layout over the display, so that I edit zones where they will be used. [Phase]
2. As the user, I want click to split a zone top and bottom, right-click (or ⇧-click) to split it left and right, and divider drags that stick to halves, thirds, quarters and neighbouring edges, so that drawing is quick and precise. [BRIEF-3]
3. As the user, I want to delete a zone and have its neighbour grow to fill the gap, so that zone layouts never have holes I did not ask for. [BRIEF-3]
4. As the user, I want each edit to apply at once to this workspace on this display only, with Esc reverting to the zone layout the editor opened with and Done closing the editor, so that experiments are safe and there is still no Save step. [UX-1] [UX-8]
5. As the user, I want windows already in zones to keep their zone through edits (zones have stable ids), so that splitting a zone does not reshuffle my windows. [UX-8]
6. Moved: "Save as template", with the app of each zone, is built before MVP 03 in `.scratch/archive/mvp-02-templates-with-apps/` (roadmap decision 9b). A zone layout drawn in the editor is saved through it.
7. As the user, I want to share a window from another workspace instead of moving it, by holding a modifier when I drop it or by choosing "Share" in the "+" menu, so that one window can live in several workspaces. The modifier is an open item: UX-13 chose ⌥, which conflicts with macOS's ⌥-drag tiling. [UX-3] [UX-13] [OQ-14]
8. As the user, when I switch, I want a shared window to come along and fit into the target workspace's placement for it, so that each workspace shows it where it belongs. [UX-3]
9. As the user, I want ✕ on a shared window in build mode to remove it from this workspace only, so that unsharing is one click. [UX-14] [OQ-9]
10. As the user, I want a hotkey that brings the next window of the zone under the front window to the front, so that stacked windows are reachable from the keyboard. [UX-7]

## Implementation Decisions

- The MVP 01 invariant "every tracked window is a member of exactly one workspace" becomes "of at least one". The reducer's switch rule already restores by placement, so a shared window is restored rather than parked when the target includes it.
- ⌘Tab to a parked shared window prefers the most recently active of its workspaces.
- The editor is a trimmed port of Plonk's: split, divider drag with magnet, delete-and-heal. Every edit is a reducer event applied at once (UX-1); the editor keeps the zone layout it opened with so that Esc can restore it, and Done closes. Zone names, per-layout gaps and keyboard editing are dropped. The resize math moves into the pure zone geometry, with Plonk's zone layout editing tests ported alongside.
- User templates, and the settings file that holds them, come from `.scratch/archive/mvp-02-templates-with-apps/`, which runs before this phase (roadmap decision 9b).
- **Open item for triage** [OQ-14]: the share-on-drop modifier. ⌥ (UX-13) is macOS 15's tiling accelerator while dragging, so a ⌥-drop races macOS's own tile targets. Options: another modifier, or sharing only through "Share" in "+". Decide before ticket 03 is triaged.

## Testing Decisions

- The seams stay those of MVP 01. The editor's split, divider and heal math are pure geometry functions with table tests, including Plonk's ported editing tests. Live edits, Esc and Done are reducer tests on the zone layout and the placements.
- Sharing is covered by reducer tests (share, switch, unshare, ⌘Tab) and the random-sequence generator with the "at least one workspace" invariant.
- Prior art: MVP 01's ported geometry tests and its codec tests.

## Out of Scope

Zone names, gaps, keyboard editing in the editor, importing Plonk's community layouts, pinned apps visible in every workspace without sharing.

## Release gate

MVP 04 is released when the human has worked through this list on an installed build and the main session has recorded the result as a feature-level Log line in the ledger. No Issue lists these items.

1. Edit a zone layout in the editor: edits show at once, the magnet feels right, Esc restores the zone layout the editor opened with, and Done keeps the edits.
2. Share a chat window into two workspaces with the chosen modifier (or "Share") and switch between them; with macOS tiling on, the drop does not trigger macOS's tiling.
3. Cycle a stack of windows in one zone.

## Further Notes

- The ticket list is a sketch for triage; it gets detailed once MVP 01 to 03 have been lived with.
- Notes for this phase's triage, from the roadmap review (`/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/roadmap-review-2026-11-19/roadmap-review-brief.md`, outside this repository; R, A, B and C ids name its items). The owner chose to keep them as notes until this triage (roadmap decision 7 in `owner-decisions.md` in the same folder, where every "roadmap decision n" in this file is answer n). E15 and E16 are the owner's answers in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/plan-2026-11-19/owner-decisions.md`, D1 in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/cli-review-2026-11-19/owner-decisions.md`. None of these notes is decided unless it cites an owner answer:
  - Issue 03 also takes over a template apply: a listed app whose window is open in another workspace is shared into the workspace being set up (roadmap decision 3). Until this Issue exists, `.scratch/archive/mvp-02-templates-with-apps/` leaves that window where it is and reports it (roadmap decision 3-interim).
  - A4 (plan step 7 f): the Implementation Decisions line on the invariant is wrong for shown windows. `assertDesk` leaves a shown member where it is (`WorkspaceState+Switch.swift`), so a shared window shown in the source workspace needs a new switch rule to be refitted to the target's placement, or stays where it is. The invariant also gains "no workspace holds two members of one window". MVP 02's one-to-one re-match gives way to sharing here (E16). Refit or not is for this triage (roadmap decision 12).
  - A5: Issue 03's invariant line gains the same clause; a re-match row covers a missing member present in two workspaces (E16); a shared window moved or dropped onto another display (mvp-02-apps-come-back #06, E15, until MVP 03) becomes missing in every workspace that holds it or in the active one only (owner). Its Also-needs adds mvp-02-apps-come-back #01 (missing members), #09 (the re-match assignment) and #03 (re-match at relaunch).
  - R6 / B15: list in Issue 03 the paths that assume one owner per window, each decided and tested: activation (first owner), `markFocused` (writes `lastFocused` in every holder), `bringIntoActiveWorkspace`, `sendFrontWindow`, `delete`, `cancelNewWorkspace`, `followComebacks`, the drop on another display (E15) and re-match (E16). Issue 03 may split (1 Issue becomes 2-5); the cut is for this triage (roadmap decision 12), and so is when a wider membership helper is extracted.
  - B16: a window of another workspace is parked, and a drag arms only over a shown member of the active workspace (`WorkspaceState+Pointer.swift`, OQ-4), so share-on-drop has no drag source as the rules stand. That is evidence for OQ-14's "Share only through '+'".
  - B17: Esc is already a global hotkey bound to `setBuildMode(false)` while building (`HotkeyBinding.swift`). What Esc does with the editor open (revert and stay, revert and leave, or leave) is for this triage (roadmap decision 12), with a reducer test for it.
  - C12: one reducer event per divider drag, sent on release, with the view previewing the drag; the opening snapshot is transient and not written to the runtime state (every persisted change writes `state.json`).
  - C13: `ZoneGeometry` has no split or resize function today, so Issue 01's "moves into the pure zone geometry" reads better as "split, adjust and remove-and-heal are ported from Plonk's editor into the pure zone geometry".
  - C14: Issue 04 needs a key with a key code in `Hotkey.keyCodes` (only 0-9, N, M and ⎋ today) and a cycle order (focus history or member order).
  - C15: ⌘Tab recency per workspace, stored apart from `lastFocused`, because `markFocused` writes every holder.
  - C16: "pinned apps" in Out of Scope means an app shown in every workspace; it does not exclude templates that hold apps (D1).
