# 01: The pointer follows a switch to another display

**What to build:** when a switch makes another display the focused display, koko moves the mouse pointer onto that display, so it lands where the keyboard focus went. Today koko never moves the pointer. There is no pointer-warp call anywhere in `Sources/`, and nothing in git history ever had one.

Owner, 2026-12-01: with the AW2724HF showing workspace 2 and the built-in display showing workspace 5, clicking workspace 5 in the bar focuses the built-in display's front window, but the pointer stays on the AW2724HF. Then the first click goes to the wrong display.

Today's rule (`docs/spec/switching-and-show-all.md`, "Switching to the workspace another display shows"; `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:35-50`): a switch to the workspace another display shows moves no window. That display becomes the focused display, and its front window is focused. When it shows no window, koko is activated. That branch is where the pointer would move.

## Decisions (owner, 2026-12-01)

1. **Which switches.** Only a switch to the workspace another display shows, the case above. Ordinary switches never move the pointer.
2. **Where it lands.** The centre of the window koko focused on that display. When that display shows no window, the centre of its visible frame.
3. **Only when needed.** A pointer already on the target display stays where it is.
4. **A setting.** The `settings.json` key `pointerFollowsDisplay` (a Boolean, `true` by default) turns the behaviour off. It has no Settings window row. It is decoded leniently and always written, as the waiting-place keys are, and the core reads it through the event that carries the settings to it.

## Sketch

- Core: a new `Effect` case that carries the point to move the pointer to, issued after the focus in the branch above. The core already has each display's frames and the focused window's frame, so it needs nothing new from the platform.
- Platform: the effect dispatch moves the pointer with `CGWarpMouseCursorPosition`. Then it re-associates the mouse with the pointer (`CGAssociateMouseAndMouseCursorPosition(true)`), so the next physical move does not stall. Check both calls against Apple's documentation before use; they are named here from memory. It first reads the pointer's location, so that a pointer already on the target display is left alone (decision 3).
- No change to state, `state.json` or the read model. The event log names the effect.
- A pointer move must never start a drag or move a window. koko's own mouse tap sees the warp as a move with no button down, which arms nothing (`docs/spec/zone-resize.md`). Verify that.

**Blocked by:** none

**Status:** ready-for-agent

Multi-display status: the whole behaviour exists only with two or more displays. The owner has not hand-checked multiple displays, so the Release gate needs a hand check with the AW2724HF and the built-in display.

- [ ] Core test, written first and seen failing: a switch to the workspace the other display shows issues the focus, then a pointer move to the centre of the focused window; with no window shown there, to the centre of that display's visible frame.
- [ ] Core test: a switch that keeps the focused display issues no pointer move.
- [ ] Core test: the effect order is restores, parks, focus, then the pointer move.
- [ ] Platform test with fakes: the dispatch skips the move when the pointer is already on the target display.
- [ ] Core test: with `pointerFollowsDisplay` false, the same switch issues no pointer move.
- [ ] Settings codec test: a missing or non-Boolean `pointerFollowsDisplay` reads as `true`, `false` reads as given, and the key is always written.
- [ ] `docs/spec/switching-and-show-all.md` describes the pointer move in the section above.

E2E: hand check in `docs/manual-checks.md`. Add a check: with workspace 2 on the AW2724HF and workspace 5 on the built-in display, the pointer on the AW2724HF, click workspace 5 in the bar and press ⌃⌥⌘5. Each time, the pointer lands on the built-in display, and the next click goes to the built-in display's front window.

## Comments

**Not done: `focusDisplay` does not move the pointer (owner, 2026-12-01).** The code is small: `focusDisplay` (`WorkspaceState+Switch.swift`) already returns the same `focusEffect(on:)` as the switch's other-display branch, so the pointer move would be about three lines there. It was left out because of who sends that event:

- **`koko focus-display`** (`CommandResolver`). Scripts, Raycast and agents run it. From Raycast a pointer move is likely wanted. From an agent running in the background, it would take the mouse from the owner mid-task.
- **The Workspaces page's arrange button** in the Settings window (`WorkspacesPageView.swift`, `arrange`). It focuses the display that shows the workspace before build mode, so a click in the Settings window would throw the pointer onto the other display.

If daily use asks for it from Raycast, a separate Issue can add it for the CLI only. That means a flag on the event, such as `.focusDisplay(display, movesPointer:)`, or a separate event, so that the Settings button stays as it is.
