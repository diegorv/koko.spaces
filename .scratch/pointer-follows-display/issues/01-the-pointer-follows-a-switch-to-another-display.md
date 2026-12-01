# 01: The pointer follows a switch to another display

**What to build:** when a switch makes another display the focused display, koko moves the mouse pointer onto that display, so it lands where the keyboard focus went. Today koko never moves the pointer. There is no pointer-warp call anywhere in `Sources/`, and nothing in git history ever had one.

Owner, 2026-12-01: with the AW2724HF showing workspace 2 and the built-in display showing workspace 5, clicking workspace 5 in the bar focuses the built-in display's front window, but the pointer stays on the AW2724HF. Then the first click goes to the wrong display.

Today's rule (`docs/spec/switching-and-show-all.md`, "Switching to the workspace another display shows"; `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:35-50`): a switch to the workspace another display shows moves no window. That display becomes the focused display, and its front window is focused. When it shows no window, koko is activated. That branch is where the pointer would move.

## Open questions for the owner

1. **Which switches move the pointer.**
   - (a) Only a switch to the workspace another display shows, the case above. Recommended.
   - (b) Also any switch whose target display is not the one under the pointer. A hotkey acts on the focused display, which can differ from the display under the pointer, so this would move the pointer on ordinary switches too.
2. **Where it lands.**
   - (a) The centre of the focused window. Recommended.
   - (b) The centre of the display's visible frame.

   Either way, a display that shows no window would take the centre of its visible frame.
3. **Only when the pointer is on another display.** Recommended yes: a pointer already on the target display stays where it is.
4. **A setting.** Should a `settings.json` key turn it off, as the other behaviours have? Recommended yes, on by default, with no Settings window row, like the waiting-place keys.

## Sketch, once the questions are answered

- Core: a new `Effect` case that carries the point to move the pointer to, issued after the focus in the branch above. The core already has each display's frames and the focused window's frame, so it needs nothing new from the platform.
- Platform: the effect dispatch moves the pointer with `CGWarpMouseCursorPosition`. Then it re-associates the mouse with the pointer (`CGAssociateMouseAndMouseCursorPosition(true)`), so the next physical move does not stall. Check both calls against Apple's documentation before use; they are named here from memory. It first reads the pointer's location, so that a pointer already on the target display is left alone (question 3).
- No change to state, `state.json` or the read model. The event log names the effect.
- A pointer move must never start a drag or move a window. koko's own mouse tap sees the warp as a move with no button down, which arms nothing (`docs/spec/zone-resize.md`). Verify that.

**Blocked by:** none

**Status:** needs-triage

Multi-display status: the whole behaviour exists only with two or more displays. The owner has not hand-checked multiple displays, so the Release gate needs a hand check with the AW2724HF and the built-in display.

- [ ] Core test, written first and seen failing: a switch to the workspace the other display shows issues the focus, then a pointer move to the point question 2 chose.
- [ ] Core test: a switch that keeps the focused display issues no pointer move (with question 1 (a)).
- [ ] Core test: the effect order is restores, parks, focus, then the pointer move.
- [ ] Platform test with fakes: the dispatch skips the move when the pointer is already on the target display.
- [ ] Settings codec test for the key, if question 4 says so.
- [ ] `docs/spec/switching-and-show-all.md` describes the pointer move in the section above.

E2E: hand check in `docs/manual-checks.md`. Add a check: with workspace 2 on the AW2724HF and workspace 5 on the built-in display, the pointer on the AW2724HF, click workspace 5 in the bar and press ⌃⌥⌘5. Each time, the pointer lands on the built-in display, and the next click goes to the built-in display's front window.

## Comments
