# Issue 24 discovery

Reducer-only change; no earlier work folder to repeat. The fallback already lives in `focusNextMember` (story 60, `sendFrontWindow`).

## Files
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:22-46`: `sendFrontWindow` sets `workspaces[target].lastFocused = memberID` (before the show-all guard, so it holds there too). `focusNextMember` (`:48-67`) becomes a shared `focusShownMember(ofWorkspaceAt:preferring:)`: the first shown member (not left alone) in `preferring`, else the one with the lowest window key; it becomes `lastFocused` and the head of `focusHistory`. Send passes `focusHistory`.
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:156-164`: `focusEffect()` becomes mutating and calls the shared helper on the active workspace with `preferring: [lastFocused]`. Used by `switchDesk(to:)` (`:27`) and `cancelNewWorkspace` (`:80`).
- `Tests/KokoCoreTests/SwitchTests.swift`: the three acceptance tests.
- `.scratch/mvp-01-one-display/spec.md:265,271`: the `switchTo(b)` and `sendFrontWindow(n)` rows.

## Plan (test first)
1. Test "two windows sent to 2, then a switch to 2 focuses the last one sent", where the last one sent has the higher key, so the lowest-key fallback alone cannot pass it -> fails today (nothing focused) -> fallback in switch makes it focus the lower key, still red -> `lastFocused` on send makes it green.
2. Test "nil `lastFocused` (set directly), two shown members": focus the lower key, and it becomes `lastFocused`.
3. Test "switch to a workspace with no members": no focus effect.
4. Shared helper, the two spec rows, then the targeted checks.

## Prior art
`SwitchTests.twoWorkspaces()` (Notes keys 3, 4 in workspace 2) for tests 2-3; `SendTests.desk()` pattern for test 1 (Terminal 11/12 sent with ⌃⌥⌘⇧2).

## Expectations this Issue changes on purpose
- `SwitchTests` "a switch focuses nothing when the target's last focused member is left alone": now focuses the shown member with the lowest key (key 3) and is renamed to say so.
- `SendTests` "with no tracked front window sending changes nothing": its setup switch now focuses window 11 and makes it `lastFocused`, so the setup clears `lastFocused` directly after the switch to keep the precondition. The assertions stay.
- Found while building: `ShowAllTests` "a switch after show all parks again according to the target" (workspace 2's only window was never focused) now also expects its focus.
All three are named in the Issue's Comments.

## Risks / defaults taken
- The switch fallback uses the lowest window key only, not the focus history (the Issue's wording); send keeps history first.
- A switch now also moves the focused member to the head of `focusHistory`, as the `activated` event that follows the focus would.
- `cancelNewWorkspace` shares `focusEffect`, so it gains the fallback too (the spec calls it a switch to `previous`).
- `GLOSSARY.md` "Most recently focused member" ("last had focus while that workspace was active") is not in the Issue's Files; left as is and reported.
