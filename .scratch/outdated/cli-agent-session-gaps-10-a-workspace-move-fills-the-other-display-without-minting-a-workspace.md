# 10: A workspace move fills the other display without minting a workspace

**What to build:** On 2026-11-27, `koko move-workspace 2 --display <Dell>`, while the MacBook showed workspace 2, made koko create an empty "Workspace 3 (new)" for the MacBook. The owner never asked for it. Nothing ever deletes an empty minted workspace, and the agent then gave that workspace a preferred display without knowing it was the minted one.

The fill is `fillerWorkspace(...) ?? mintWorkspace()` (`WorkspaceState+MoveWorkspace.swift:55-63`, `+DisplayAssignment.swift:66-75`). It picks a hidden workspace that prefers the display, else an empty hidden one, else a new one. It never picks the workspace just hidden, because a move must never end as a swap (ADR-0014; owner decisions of 2026-11-24 in `.scratch/archived/workspace-move-swap/spec.md:10`). ADR-0010 requires every connected display to show exactly one workspace.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift, Tests/KokoCoreTests/MoveWorkspaceTests.swift, docs/adr/0014-move-hides-swap-is-explicit.md, docs/spec/displays.md, docs/spec/cli.md, GLOSSARY.md, skills/koko/SKILL.md

**Blocked by:** none

**Status:** wontfix

**Notes:**

The analysis's alternatives for the last step of the fill, replacing "a new one":

- **(a) The lowest hidden workspace, even a non-empty one.** This drags windows the owner did not ask for onto the display, which is what the empty-only rule avoids.
- **(b) The display's `previous`,** when it is hidden and is not the workspace just hidden. This is closest to "go back where I was", like ⌃⌥⌘B. The spec gives no reason against it.
- **(c) Refuse without a flag** (`--allow-new`). This fits "a command does what it says", but the ⌃⌥⌘⇧→ hotkey has no flag and would need a HUD refusal.
- **(d) Keep minting, and delete a minted workspace once it is empty and hidden.** This is new behaviour, and it touches "Delete is refused while workspaces ≤ displays".

Recommended: (b), then the minted fallback only when no previous qualifies.

**Owner decisions, 2026-11-27:**

- After "prefers this display" and "empty hidden", the fill is the display's `previous` when it is hidden and is not the workspace just hidden; a new workspace is made only when no `previous` qualifies.
- A made workspace is not deleted automatically. ADR-0014 gets the amendment.

**Questions that were asked:**

1. Which fill comes after "prefers this display" and "empty hidden": (b), (a), (c) or (d)?
2. Should a minted workspace that is left empty and hidden be deleted automatically?

- [ ] Test first, in `MoveWorkspaceTests`: "a move with no preferred or empty hidden workspace shows the source display's hidden previous, not a new one".
- [ ] Test first: when no previous qualifies, the chosen fallback holds (per the owner's answer).
- [ ] Existing `MoveWorkspaceTests` that assert minting change only where the owner's answer changes them, each named in the Comments.
- [ ] ADR-0014 amended, and the specs, glossary and skill updated.
- [ ] The typecheck check and the full suite pass.

E2E: displays-01

## Comments

- 2026-11-27: opened from the CLI session review (ownership analysis).
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `ready-for-agent`.
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so its feature could be archived.
