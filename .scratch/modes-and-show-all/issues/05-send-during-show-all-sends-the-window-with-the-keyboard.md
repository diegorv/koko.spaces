# 05: Send during show all sends the window with the keyboard

**Status:** ready-for-agent

**Blocked by:** 04

**What to build:** See `../spec.md`, owner decision 5 (2026-11-25). During show all the send hotkey (⌃⌥⌘⇧<n>) and `koko send --window front` act on the shown workspace's last-focused window, not the window just clicked: activations during show all do not update the front window (`WorkspaceState+Activated.swift:39-44`, `:82-90`; `WorkspaceState+Send.swift:26-41`, `:132-141`). From now on, during show all, the front window is the tracked window that has the keyboard; when the keyboard is on a window koko does not track (koko's own windows, a dialog, an ignored app), the send is refused with a HUD "No koko window has the keyboard". (After Issue 01, `koko send` itself is refused during show all, so only the hotkey reaches this.)

Multi-display: the window with the keyboard may be on either display; core test on fixture A. Not hand-checked on two monitors.

- [ ] Core: during show all an activation of a tracked window records it as that display's front window for send (without switching or ending show all, as today); the send hotkey sends it and ends show all as Issue 01 says. Tests in `ShowAllTests`/`SendTests`: click window B of a hidden workspace during show all, send hotkey → B is sent, not the shown workspace's last-focused window.
- [ ] Untracked keyboard owner during show all: no state change, `.announce("No koko window has the keyboard")` (core test).
- [ ] Docs: `docs/spec/switching-and-show-all.md`, `docs/spec/send-and-hotkeys.md`.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
