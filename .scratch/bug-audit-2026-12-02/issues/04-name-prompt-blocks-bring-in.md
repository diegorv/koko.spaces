# 04: An activation during the new-workspace name prompt pulls in no window

**What to build:** While the ⌃⌥⌘N name prompt is open, activating an app whose window sits in a hidden workspace (⌘Tab, a Dock click) no longer brings that window into the provisional workspace, matching the fill, app rule and seat paths, which already wait for the prompt.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (switching area; a second reading confirmed it)

## Problem and evidence

`Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:62-65` takes the build-mode bring-in branch (`if desk.view == .building { return bringIntoActiveWorkspace(...) }`) with no `namePrompt` check, and `newWorkspace` sets the view to `.building` (`WorkspaceState+Switch.swift:196-198`). `bringIntoActiveWorkspace` moves the member with the default `.forget` (`Activated.swift:148`, `WorkspaceState+Membership.swift:90-95`), which forgets its placements in every variant. `cancelNewWorkspace` then moves every member of the provisional workspace into the destination (`Switch.swift:257-268`). Every other way into another workspace is gated on `namePrompt == nil`: `WorkspaceState+Fill.swift:117`, `:243`, `WorkspaceState+AppRules.swift:9`, `WorkspaceState+Seats.swift:100`. The build panel that would explain the bring-in is hidden while the prompt is open (`BuildModePanelModel.swift:27`, `:76`).

Trigger: ⌃⌥⌘N, then ⌘Tab to an app whose only window is parked in hidden workspace 3 (say, to copy a name). The HUD says it was brought into Workspace 4. Esc deletes Workspace 4, and the window becomes a member of the previous workspace. Workspace 3 has lost it, with its placements in every variant. The window stays visible, and a send recovers its membership but not its placements.

## Acceptance criteria

- [ ] With the name prompt open, an activation of a hidden workspace's window changes no membership and no placement.
- [ ] Decide and test what it does instead: change nothing, or switch as outside build mode (a switch closes the prompt, as any switch does).
- [ ] After the prompt is confirmed or cancelled, the bring-in works as today.
- [ ] `ActivatedTests` and `NewWorkspaceTests` cover the prompt-open case.
- [ ] `docs/spec/build-mode-and-templates.md` states the rule.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. Not reproduced live. No `E2E:` line yet: triage picks the scenarios.
