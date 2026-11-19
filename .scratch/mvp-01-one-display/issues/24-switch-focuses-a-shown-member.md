# 24: A switch always focuses a shown member

**What to build:** after a switch, focus lands on a window of the new workspace whenever it has one shown. Today a switch focuses the workspace's most recently focused member and nothing when it has none, so focus stays on the app that was in front, whose window is now parked: what the user types goes to a window they cannot see. A workspace whose windows all arrived through ⌃⌥⌘⇧n has no most recently focused member.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Switch.swift, Sources/KokoCore/Workspace/WorkspaceState+Send.swift, Tests/KokoCoreTests/, .scratch/mvp-01-one-display/spec.md

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Found by the release gate on 2026-11-18: Terminal and Notes sent to workspace 2 with ⌃⌥⌘⇧2, then ⌃⌥⌘2; `lastFocused` of workspace 2 was nil, nothing was focused, and Chrome (parked in workspace 1) stayed frontmost.
- **Send**: the window sent was the front window, so it becomes the target workspace's most recently focused member (`lastFocused`), replacing the one it had.
- **Switch**: when the target's most recently focused member is nil, not shown or left alone, the shown member (not left alone) with the lowest window key is focused and becomes its most recently focused member. This is the fallback `focusNextMember` in `WorkspaceState+Send.swift` already uses after a send (story 60); share it rather than writing it twice. A workspace with no shown member still focuses nothing.
- Update the spec's "Core rules" rows for `switchTo(b)` and `sendFrontWindow(n)` to say this.

**User stories:** 52, 58, 60.
**Glossary:** most recently focused member, switch, send.
**Rules:** SW-23, SW-40.

- [ ] A reducer test: two windows sent to workspace 2, then a switch to 2: the last one sent is focused.
- [ ] A reducer test: a workspace whose most recently focused member is nil (set up directly) and two shown members: a switch to it focuses the one with the lower window key, and it becomes the most recently focused member.
- [ ] A reducer test: a switch to a workspace with no members returns no focus effect.
- [ ] The existing switch and send tests still pass unchanged, apart from expectations this Issue changes on purpose (each named in the Issue's Comments).
- [ ] The typecheck check and the full suite pass.

## Comments
