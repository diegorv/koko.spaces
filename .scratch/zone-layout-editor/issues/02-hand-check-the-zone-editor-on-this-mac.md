# 02: Hand check: the zone editor on this Mac

**What to build:** nothing. This is the owner's hand check of Issue 01 on an installed build (SW-24). The editor is koko's first window that takes clicks and keys over a display, and Issues 03 to 05 build on it, so it is checked before them. The precedent is [`.scratch/archived/zone-resize/issues/03-divider-resize-on-this-mac.md`](../../archived/zone-resize/issues/03-divider-resize-on-this-mac.md).

**Files:** none (results in Comments)

**Blocked by:** 01

**Status:** needs-triage

**Notes:**

- The status becomes `ready-for-human` when Issue 01 is resolved.
- Setup: the MacBook Air as the main display, with the AW2724HF above it. Back up `~/Library/Application Support/dev.diegorv.koko-spaces/settings.json` first, and restore it byte for byte at the end.
- Record each check as pass or fail with one line of what was seen. A failure becomes a new Issue in this folder, not a fix here.

Checks:
1. In build mode on the MacBook, "Edit zones…" opens the editor. Its zones line up exactly with the zone overlay, with no offset from the menu bar, the Dock or the bar.
2. The same on the AW2724HF, the display above main. The panel is not pushed down by macOS.
3. Click splits top and bottom where clicked, rounded to 5 %. Right-click and ⇧-click split left and right. A zone too small to split does nothing.
4. While editing, no window moves. The windows under the editor do not start a drag when the editor is clicked.
5. Done: the windows of the split zones move once to their new frames, and the overlay shows the new numbers. A relaunch keeps the layout (settings.json and state.json).
6. Esc and Cancel close the editor with nothing changed, and build mode is still on. Then Esc leaves build mode as before.
7. With the editor open, ⌃⌥⌘ workspace switches, send, show all, ⌃⌥⌘N and the variant hotkey do nothing. They work again after the editor closes.
8. With the editor open, unplug the AW2724HF (or plug it in). The editor closes and the HUD says "Zone edit discarded: displays changed".
9. With the editor open, ⌘Tab to another app and back. The editor still takes clicks and Esc.
10. A native full-screen app on the other display: the editor still opens over the build display.

- [ ] Every check recorded in Comments, with the build's commit sha.

## Comments
