# 17: New workspace flow: name prompt into build mode

**What to build:** creating a workspace becomes one motion. ⌃⌥⌘N, or New workspace in the menu, parks every window, then a small prompt asks for the name with "Workspace n" pre-filled and selected, and Return accepts it and goes straight into build mode. Cancel or Esc at the prompt discards the new workspace and brings back the workspace the user came from, so a mistaken ⌃⌥⌘N costs nothing.

**Blocked by:** 16

**Status:** resolved

**Notes:**

- **Core**:
  - `newWorkspace` already parks everything and sets the building view (Issue 10).
  - Confirming the prompt sends `rename` with the typed name. Build mode then shows its panel and zones (Issue 16).
  - `cancelNewWorkspace` deletes the workspace just created and switches to `previous`, freeing its number. Any window that joined it meanwhile becomes a member of `previous`, so no window is ever stranded (UX-20).
- **Name prompt** (SW-17): an AppKit-owned, non-activating panel that can become key (Spotlight-style), hosting SwiftUI content, with the text field's content selected. Return confirms and Esc cancels. `NSApp.activate()` is cooperative and can be refused, so the panel makes itself key without relying on koko becoming active. Its pre-filled text comes from a pure projection of the state: the new workspace's name. While the prompt is open, the build-mode Esc hotkey from Issue 16 is not registered, so the prompt receives Esc itself.
- **Menu**: New workspace uses this flow.

**User stories:** 22, 23, 24, 27.
**Glossary:** workspace, workspace number, name prompt, build mode, active workspace, switch.
**Rules:** SW-17, SW-23, SW-25, SW-40; ADR-0002.

- [x] Reducer tests: `newWorkspace` followed by `rename` to "Code" keeps its number and the building view; `newWorkspace` followed by `cancelNewWorkspace` removes it, returns the same effects as switching to `previous`, and the next `newWorkspace` gets the same number again.
- [x] A reducer test: a window that joined the new workspace before the cancel ends up a member of the previous workspace, shown.
- [x] A projection test: the prompt's pre-filled text is "Workspace 3" when 3 is the new workspace's number.
- [x] An Engine test with a fake hotkey service: while the name prompt is open the build-mode Esc hotkey is not registered, and it is registered once the name is confirmed.
- [x] The random-sequence generator includes `cancelNewWorkspace`, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/17-new-workspace-name-prompt`: new workspace opens a name prompt pre-filled with "Workspace N", then build mode; cancel removes it and returns to the previous workspace. Fix round: `newWorkspace` is a no-op while the prompt is open; `NamePromptController.show()` returns early when already visible; RandomEvents doc comment reflowed. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full `swift test` at d105284 exit=0, 0 failures. Reviews: round 1 APPROVED, round 2 APPROVED.
