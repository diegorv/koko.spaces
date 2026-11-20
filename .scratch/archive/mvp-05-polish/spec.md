# MVP 05: Polish

Status: needs-triage

Thin on purpose: this gets detailed after the earlier phases are in daily use. A tag `[OQ-n]` points to decision n in the open-questions decision record (`docs/decisions/open-questions.md`).

## Problem Statement

With several workspaces it gets hard to remember what each number holds, and the fixed ⌃⌥⌘ hotkeys may clash with other tools or with the user's habits.

## Solution

A visual workspace switcher shows each workspace as a thumbnail and lets the user pick one by keyboard or mouse. A settings window lets the user change every hotkey, with conflict warnings. Workspaces can be renumbered.

## User Stories

1. As the user, I want a switcher that shows my workspaces as thumbnails with their names and numbers, so that I can find a workspace without remembering its number. [Phase]
2. As the user, I want to move through the switcher with arrows or digits and confirm with Return, so that it is as fast as the hotkeys. [Phase]
3. As the user, I want to change any koko hotkey in a settings window, with a warning when a combination is taken, so that koko fits around my other tools. [Phase] [UX: hotkeys]
4. As the user, I want to change a workspace's number (reorder) from the menu or the build-mode panel, so that the order matches how I think about them. [UX-6] [OQ-10]

## Implementation Decisions

- Thumbnails: what is used to draw them (zone layout with app icons in their zones, or window snapshots, which need the Screen Recording permission) is to be decided. Avoiding a second permission is the default.
- Hotkey bindings, already data in MVP 01, move into the settings file. A recorder UI is either ported from Plonk or taken from the KeyboardShortcuts package; decide then, against the zero-dependency default.
- Reordering swaps numbers between two workspaces; numbers stay unique and in 1 to 9.

## Testing Decisions

- The seams stay those of MVP 01. The switcher is a pure model of the state (entries, selection, keys) with reducer-style tests; reordering is a reducer test with invariant 7.
- Hotkey changes are tested with a fake hotkey service (unregister old, register new) and settings-file codec tests (defaults equal to the MVP 01 keys).
- Prior art: MVP 01's bindings-table and status menu model tests.

## Out of Scope

Themes, updates, diagnostics export.

## Release gate

MVP 05 is released when the human has worked through this list on an installed build and the main session has recorded the result as a feature-level Log line in the ledger. No Issue lists these items.

1. Rebind a hotkey: the old one stops working and the new one swallows its key.
2. Choose a combination that is taken: the conflict warning appears and nothing is saved.
3. Reorder two workspaces: the menu and the ⌃⌥⌘ digits follow.
4. Use the switcher from the keyboard and the mouse.

## Further Notes

- The ticket list is a sketch for triage; it gets detailed once the earlier phases have been lived with.
- Notes for this phase's triage, from the roadmap review (`/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/roadmap-review-2026-11-19/roadmap-review-brief.md`, outside this repository; B and C ids name its items). The owner chose to keep them as notes until this triage (roadmap decision 7 in `owner-decisions.md` in the same folder). None of these notes is decided:
  - Issue 01's Also-needs line names mvp-04-edit-and-share #02 as the creator of the settings file. That work moved to `.scratch/archive/mvp-02-templates-with-apps/`, which runs before this phase (roadmap decision 9b), so the settings file and its envelope (SW-35) already exist here; this Issue adds its bindings section, at most as an optional field (B18).
  - C17: only 13 keys can be registered today (`Hotkey.keyCodes`: 0-9, N, M and ⎋). Issue 01 decides at triage which keys a binding may use, and the key-code table grows to cover them; the menu draws each shortcut from the bindings instead of fixed ⌃⌥⌘ symbols; whether Esc is rebindable; and a way for HotkeyService to replace a binding while running. Two checkboxes: a combination the system refuses is reported and the old binding stays; a menu model test shows a rebound combination.
  - C18: release gate 2 mixes two meanings of "taken": a combination another koko hotkey uses (the warning appears and nothing is saved) and one the system refuses (koko says so and the old hotkey keeps working). Whether Carbon refuses a combination another app holds is unverified.
  - C19: reordering as a reducer Event that swaps the numbers of two workspaces and keeps the workspace list ordered by number, then creation; a workspace created after a reorder takes its number's place in the list; "their ⌃⌥⌘ digits" becomes "their digit shortcuts". The comment "1...9, fixed at creation" (`Workspace.swift`) becomes wrong once reorder exists.
  - C20: Issue 03's switcher: how it opens, that it draws the current configuration's main display, and how free-placed, missing and shared members are drawn are decided at triage.
  - C21: mvp-01-one-display Issue 29 (menu rows cut off) was deferred to this phase (its Comments, 2026-11-18); triage decides whether it joins.
  - C22: `docs/decisions/ux-decisions.md` has the heading "Hotkeys (MVP 01, fixed; configurable in MVP 02)", while its own roadmap row and OQ-10 say MVP 05.
