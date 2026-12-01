# 05: Draft: the focus border sits in the window stack, on a branch the owner tries

**What to build:** A rough version of option 2 (`../evaluation.md`, section 3) on a `draft/` branch that is never merged. The owner builds it locally and uses it day to day, to see whether the crossing goes away with real apps before Issues 01 to 04 are built. It answers E1 of Issue 00 in daily use; it does not replace Issue 00's measurements.

Only what the crossing needs:
- **The border's level.** The panel is at the normal window level (CG layer 0) instead of floating, with `.ignoresCycle` added to its collection behaviour.
- **The ordering.** The border model carries the outlined window's CG window id (`binding.windowID`), and every draw orders the panel directly above that id instead of "front regardless".
- **The drag tracker skips the border.** The window-under-cursor and windows-near-cursor functions take a set of window ids to skip; the pointer service reads the border panel's window number through a closure set in the composition root. Without this, a press on the focused zoned window grabs the border and arms nothing.
- **A re-order check while a border shows.** Draft-only stand-in for Issue 03's restack counter and Issue 04's hooks (option 5): a few times per second, if the panel is not directly above its window in the on-screen order, order it there again. Without it the border is half as wide after every koko switch, a click or ⌘Tab, and that would hide what the draft is meant to show.

**Blocked by:** none

**Status:** resolved

Why `ready-for-human`: relay must never launch it, because relay delivers by merging into `main`, and every merge that changes the app ships a nightly. The branch is built by hand.

## Not in this draft

- The e2e and smoke harness changes (Issue 02). Live e2e and smoke fail on this branch, because they look for the border at layer 3.
- Spaces, Mission Control, Stage Manager, a gone target and koko's own activation (Issue 00, E4, E5 and E8). Whatever the branch does there is what the owner notes.
- Docs and specs.

## Acceptance criteria

- [ ] Branch `draft/border-in-the-window-stack`, in its own worktree, never merged.
- [ ] Core tests for the skip set (written first): a skipped entry in front of a tracked window is passed over, for a press inside the window and in the ring just outside its edge.
- [ ] A core test: the border model carries the focused window's id, and nil when nothing is outlined.
- [ ] `swift build --build-tests`, `scripts/lint.sh` and `swift test` pass on the branch.
- [ ] Under `## Comments`: how to build and run the branch, and what the owner saw (Chrome bubbles and omnibox popup, free windows, a second window of the same app, picture-in-picture, dragging and resizing the focused window, Spaces and Mission Control).

## Comments

**Built (2026-12-01).** Branch `draft/border-in-the-window-stack`, worktree `koko-spaces-github.worktrees/draft-border-in-the-window-stack`, commits `83f32b19` (core: skip set and window id, with tests) and `91470d3f` (platform: layer 0, ordering above the window id, the pointer skip, the 250 ms re-order check). `swift build --build-tests`, `scripts/lint.sh` and `swift test` pass. Not hand-checked yet.

To try it: from that worktree, `scripts/install.sh` (builds, signs, installs into /Applications and relaunches). To go back: `scripts/install.sh` from `main`, or the nightly .dmg.

**Switched to option 3 (2026-12-01),** after Issue 00 showed that a border above the window is drawn over that window's own popups. Commit `250e2f10` on the branch: the panel is ordered directly below the outlined window with the stroke fully outside its edge (inner corner radius 12), it hides while the window is not on screen (closed, minimized, hidden, another Space), it no longer joins all Spaces, and the 250 ms check puts it back directly below the window after a raise. `swift build --build-tests`, `scripts/lint.sh` and `swift test` pass. Not hand-checked yet. The owner chose to try this draft before `../spec.md` and Issues 02 to 04 are amended.

**Merged into `main` as e908484b (2026-12-01),** at the owner's request, after drag and resize were checked on the owner's Mac with the draft installed: a press on the focused window's title bar armed koko's drag and snapped it into its zone, and a drag from the border's ring just outside the window's edge resized the window and moved the zone divider. Issues 01 to 04 now start from this code.
