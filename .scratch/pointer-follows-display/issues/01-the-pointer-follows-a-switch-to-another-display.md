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

**Status:** resolved

Multi-display status: the whole behaviour exists only with two or more displays. The owner has not hand-checked multiple displays, so the Release gate needs a hand check with the AW2724HF and the built-in display.

- [x] Core test, written first and seen failing: a switch to the workspace the other display shows issues the focus, then a pointer move to the centre of the focused window; with no window shown there, to the centre of that display's visible frame.
- [x] Core test: a switch that keeps the focused display issues no pointer move.
- [x] Core test: the effect order is restores, parks, focus, then the pointer move.
- [x] Platform test with fakes: the dispatch skips the move when the pointer is already on the target display.
- [x] Core test: with `pointerFollowsDisplay` false, the same switch issues no pointer move.
- [x] Settings codec test: a missing or non-Boolean `pointerFollowsDisplay` reads as `true`, `false` reads as given, and the key is always written.
- [x] `docs/spec/switching-and-show-all.md` describes the pointer move in the section above.

E2E: hand check in `docs/manual-checks.md`. Add a check: with workspace 2 on the AW2724HF and workspace 5 on the built-in display, the pointer on the AW2724HF, click workspace 5 in the bar and press ⌃⌥⌘5. Each time, the pointer lands on the built-in display, and the next click goes to the built-in display's front window.

## Comments

**Not done: `focusDisplay` does not move the pointer (owner, 2026-12-01).** The code is small: `focusDisplay` (`WorkspaceState+Switch.swift`) already returns the same `focusEffect(on:)` as the switch's other-display branch, so the pointer move would be about three lines there. It was left out because of who sends that event:

- **`koko focus-display`** (`CommandResolver`). Scripts, Raycast and agents run it. From Raycast a pointer move is likely wanted. From an agent running in the background, it would take the mouse from the owner mid-task.
- **The Workspaces page's arrange button** in the Settings window (`WorkspacesPageView.swift`, `arrange`). It focuses the display that shows the workspace before build mode, so a click in the Settings window would throw the pointer onto the other display.

If daily use asks for it from Raycast, a separate Issue can add it for the CLI only. That means a flag on the event, such as `.focusDisplay(display, movesPointer:)`, or a separate event, so that the Settings button stays as it is.

- 2026-12-01, branch `issue/01-the-pointer-follows-a-switch-to-another-display`: docs(pointer-follows-display): re-check Issue 01 discovery against main; feat: a switch to the workspace another display shows moves the pointer there; feat: the pointerFollowsDisplay settings key, true by default; feat: the Engine warps the pointer unless it is on the target display; docs: the pointer follows a switch to another display, and manual check 24; test: the other-display switch tests expect the pointer move; docs(pointer-follows-display): note Issue 01's build findings in discovery; docs(pointer-follows-display): review of Issue 01; fix: log the pointer move and its skip in the events log; docs(pointer-follows-display): re-review of Issue 01, round 2. Deliver: Review round 1 (claude): APPROVED, with 1 minor finding and 2 nits. All three are fixed in commit 9ca126dc. - Finding 1 (minor), fixed: the spec said the event log names `movePointer`, but nothing logged it. The EffectDispatcher now writes `movePointer` to the `events` log at notice when it warps the pointer. When the pointer is already on the target display, it writes `movePointer skipped: already on the display` instead. Both lines come from the new `EventLogLine.movePointer(skipped:)`, which has a new EventLogLineTests case. The lines are listed under "Event log" in docs/spec/persistence-and-recovery.md, and the sentence in docs/spec/switching-and-show-all.md:76 now names both, with its Evidence range updated. I left the point out of the line, although the review's example included it: event lines may not hold a frame, and the point is a window's centre. The `.debug` line in category `effects` still shows the point while streaming. - Finding 2 (nit), fixed: the summary at docs/spec/displays.md:337 now says the switch moves "the keyboard and the mouse pointer" there. - Finding 3 (nit), fixed: the edited doc comments in WorkspaceState+Handle.swift and Effect.swift are rewrapped to match the lines around them. Checks: the typecheck (swift build --build-tests && scripts/lint.sh) exited 0. EventLogLineTests failed to compile before the fix, then passed 50 tests. A batch of EngineEveryDisplayTests, EngineDispatchTests, EngineEffectsTests and EventLogTests passed 57 tests in 4 suites. No test checks that the dispatcher actually writes these lines: only the text of the lines is tested. Tests: exit=0 at e9c1933a (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/pointer-follows-display/01-deliver.log). Reviews: round 1: APPROVED (.scratch/pointer-follows-display/work/01/review.md, by claude); round 2: APPROVED (.scratch/pointer-follows-display/work/01/review-2.md, by claude). not fixed (nit): nit, Sources/KokoCore/Events/Effect.swift:10: the rewrap for the previous finding 3 moved the overflow to the end of the comment, so line 10 is 110 columns while the lines around it are at most 80. Fix: put the last sentence on a line of its own.. These nits are not tracked further.
