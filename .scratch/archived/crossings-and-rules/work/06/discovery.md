# Issue 06 discovery: a replug takes back only a hidden workspace

## Files that change

- `Sources/KokoCore/Workspace/Desk.swift:3-37`: new `held: [DisplayID: WorkspaceID]`, the returning workspace a connected display took by itself at unplug and still shows with no switch or move on it since. Init default `[:]`, decoded as `[:]` when missing (no migration; schema stays).
- `WorkspaceState+DisplayChange.swift:70-75` (`adoptDisplays`): the takeover sets `held[survivor] = lost`; gone displays lose their `held` entry.
- `WorkspaceState+DisplayAssignment.swift:12-36` (`assignWorkspacesToDisplays`): a returning workspace is taken back when hidden, or when the display showing it holds it (`held`, cleared there); otherwise it stays and the returning display gets the move's filler (below). A display that shows a workspace again loses its `returning` entry, as today.
- `WorkspaceState+MoveWorkspace.swift:52-61`: the move's filler choice becomes a helper (`fillerWorkspace(for:excluding:)`) shared with the assignment; `moveWorkspaceToDisplay` and `swapShownWorkspaces` clear `held` on both displays.
- `WorkspaceState+Switch.swift:49-51` (`switchDesk`, a switch that changes the display), `:114` (`newWorkspace`): clear `held[display]`. `cancelNewWorkspace` needs nothing (a held display entering build mode was cleared by `newWorkspace`). Delete goes through `switchDesk`.
- `WorkspaceState+Invariants.swift:13-28`, `Invariant.swift:4-7`: invariant 1 also checks `held`: key connected, it shows that workspace, and it is some gone display's `returning` value.
- Docs: ADR-0010 amendment (bullet 8), `docs/spec/displays.md:127-142, :183-194` (assignment step 1, Plugging back in), GLOSSARY Returning workspace and Desk.

## Plan (test-first)

1. `DisplayAssignmentTests` ~:97-115 rewritten (decision changed, noted in Comments): held → taken back with the old expectations; not held → stays, the returning display gets a hidden workspace preferring it, else the lowest hidden empty one preferring no other connected display, else a new one. Red, then green in the assignment.
2. `DisplayChangeKeepsWorkspacesTests`: owner flows on fixture A: unplug takeover then switch away and back on the MacBook → replug leaves it there; a switch of the MacBook to the AW's returning workspace (hidden) at unplug of a non-empty desk, a `moveWorkspaceToDisplay` during the absence on three displays → stays. Flap ~:206, lid ~:477, mid-drag ~:230 unchanged.
3. `InvariantTests`: a `held` entry on a gone display, on a display showing another workspace, and naming no `returning` value each break invariant 1. Green in the checker.
4. Codec: `held` round-trips and a desk without it decodes `[:]` (`RuntimeStateCodecTests` ~:470 pattern).
5. Docs.

## Prior art

`DisplayAssignmentTests` helpers (`withoutTheExternalEntry`, `addWorkspace`), `DisplayChangeKeepsWorkspacesTests` `World`/`observe`, `MoveWorkspaceTests.threeDisplays()` and its preferred-display tests.

## Defaults taken

- The returning display's fallback when its workspace stays is the move's filler rule exactly (preferred hidden; else lowest hidden empty preferring no other connected display; else minted): the Issue says "as workspace-move-swap Issue 01's source display does" and "what assignWorkspacesToDisplays gives otherwise", so an existing empty hidden workspace is reused before minting. Other assignment fallbacks are unchanged.
- A switch to the workspace the display already shows changes nothing and keeps the mark; a switch away (even back again) clears it. `koko swap` counts as a move.
- Name: `held` ("a survivor holds the lost display's workspace until it comes back", ADR-0010 bullet 7).

## Risks

- At a relaunch `preferredDisplays` is empty until the Engine sends the settings, so a relaunch-time replug ignores preferences.
- Multi-display not hand-checked (Issue says so).
