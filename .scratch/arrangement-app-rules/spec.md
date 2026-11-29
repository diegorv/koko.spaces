# A saved arrangement writes the app rules

Saved arrangements (`.scratch/archived/display-profiles/spec.md`) remember the windows that are open at the save: which workspace each display shows and where each window goes. They say nothing about a window an app opens later. That is the job of the app rules (Settings › Apps, `koko rule-set`): an app's bundle id and a workspace number, so a new window of that app joins that workspace. The owner had no app rules, so after setting up the `home` profile and saving, a reopened app's window still opened wherever it appeared.

This spec makes every save of an arrangement also write the app rules from the desk, so the Apps page always matches what was saved.

## Decisions

Settled with the owner on 2026-11-29.

- **Every save writes the rules.** Save Arrangement and Replace Saved Arrangement in the status menu, Save Current Arrangement in the Settings window, and `koko arrangement save` all go through `Engine.arrangementReply(action: .save)`, and each also writes the app rules. The owner chose this over a separate "Add Rules From Desk" button and over a save that asks first, knowing that each save changes the rules without asking.
- **The rules become exactly the desk.** After a save, the app rules are one rule per app whose windows are all in one numbered workspace, with that workspace's number. A rule for an app with no window at the save is removed, including one set by hand. The owner chose this over keeping the rules of closed apps, knowing that a hand-made rule disappears if its app is closed at a save.
- **An app with windows in two workspaces gets no rule.** Its new windows open where they appear, as with no rule today. Revisiting this is Issue 02: the owner may want two windows of one app to live in two workspaces and still have a rule.
- An app that keeps its rule keeps its "Switch to its workspace" toggle. A new rule has it off.

Settled with the owner on 2026-11-29, after a review of Issue 01 against the code:

- **Left-alone windows count.** A minimized, hidden or fullscreen window counts toward its app's rule and toward a split like any window.
- **The save says what it did.** The save's messages (the menu's HUD, the CLI) gain `App rules: <n> from the desk`, with `, <m> removed` when rules were removed; the Settings window's replace alert says the app rules are replaced too.
- **The save on quit writes no rule.** Only the three explicit saves (menu, Settings window, CLI) do.
- **The hand checks protect the owner's rules.** Manual checks that save note `koko rules` first and restore them at the end.

## Out of scope

- Seats: the save writes no seat. A rule names a workspace; the zone stays the job of seats and placements.
- Rules per profile or per monitor combination. App rules stay one list in `settings.json`; the save of any combination rewrites it.
- A rule per window, by title or otherwise (Issue 02 decides whether it is wanted).

## Testing

Which rules a desk gives is a pure function of the core state, tested in `Tests/KokoCoreTests`. The save writing them to `settings.json` through the rules path, and the menu, Settings and CLI saves doing so alike, are tested in `Tests/KokoPlatformTests`. A reopened app's window following its new rule is a hand step in `docs/manual-checks.md`, since the E2E catalogue's app rule scenario (presets-03) has no scenario file yet.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Saving an arrangement writes the app rules from the desk | none |
| 02 | Decide how an app with windows in several workspaces gets a rule | 01 |
