# Issue 08 discovery: the core names a display for every workspace read

Base: main at 9ab3051 (Issue 07 merged). A rename-only refactor in the shape of `work/02`; only what differs is listed.

## Files that change

- `Workspace/WorkspaceState.swift:25-28`, `:60-74`, `:77-84`: add transient `focusedDisplay` (left out of `CodingKeys`); remove `activeWorkspace`, `shownOnMainDisplay`, `previousOnMainDisplay`; add `shownWorkspace(on:) -> Workspace?`, `targetDisplay` (`focusedDisplay ?? main`), `targetWorkspace`.
- `+Switch.swift:20-45`: `switchTo(_:on:)`, `switchDesk(to:on:)` (sets `focusedDisplay` to the display once the switch is taken), `switchToPrevious(on:)`; `:93`, `:271` reads.
- `+Send.swift:4-9` `switchTo(number:on:)`, `:28`; `+Handle.swift:14`, `:47-52` pass main; `+Activated.swift:31-47` (set `focusedDisplay` in branches 1, 2, 4 via the switch), `:66`, `:88-97` (branch 3 sets main); `+Observed.swift:271`; `+Delete.swift:11-18`, `:53`; `+Cycle.swift:11`; `+BuildMode.swift:11`, `:43`.
- `Drag/WorkspaceState+Pointer.swift:10-12` (`.down` sets the display under the location), `:169`; `Drag/FocusBorderModel.swift:18`.
- `+DisplayChange.swift` `adoptDisplays`: a gone focused display becomes nil. `+Relaunch.swift:39-41`: reset to nil.
- `RuntimeState/RuntimeStateChange.swift:22-28`: `persistedPart` blanks it.
- Models: `BarSnapshot.swift:69`, `ReadModel.swift:92`, `StatusMenuModel.swift:151`, `:177`, `NamePromptModel.swift:47-49`, `DeleteConfirmationModel.swift:22-36`, `BuildModePanelModel.swift:28`; `KokoPlatform/Engine/Engine+Rename.swift:8`.
- Tests: every read of the three removed helpers renamed (core and Engine tests, `Support/RandomEvents.swift`); `docs/spec/persistence-and-recovery.md:194` area.

## Plan

1. Failing tests (compile-fail): new `FocusedDisplayTests.swift` (fixture A, one `@Test(arguments:)` per way of setting it; unplug; relaunch), and two `RuntimeStateCodecTests` rows (not in JSON, no state change). Commit with the field and helpers.
2. Rename every read and every `switchTo` caller to name main; set `focusedDisplay`. Commit.
3. Spec doc; Comments of the Issue list every reviewed call site. Commit. Targeted checks.

## Reads

ID reads (former `desk.active` / `desk.previous`) become the main display's entry, `desk.shown[main]` / `desk.previous[main]`, exactly what the helpers returned; `Workspace` reads (former `activeWorkspace`) become `shownWorkspace(on: main)`. Each site gets `main` from `mainDisplay` as the helpers did, so nil without a main display stays nil.

## Prior art

- `RuntimeStateCodecTests` "a change to the focused window alone is no runtime state change"; `RelaunchTests` "a relaunch starts with no focused window"; `MembersOnEveryDisplayTests.desk()` for fixture A with windows on both displays.

## Defaults taken

- A pointer `.down` at a point on no display leaves `focusedDisplay` as it is.
- "Every switch" is every `switchDesk` that passes its guard (a workspace that exists, a main display), including a switch to the shown workspace or to one shown elsewhere (Issue 09 redirects that case). `newWorkspace` and `cancelNewWorkspace` are left alone: they are not `switchTo` callers, and nothing reads the field yet.
- Branch 4 sets it through its switch (main).
- Tests: Engine tests read `desk.shown[laptop.id]`; core tests use their fixture's main id, and the random tests (whose main display changes) read `mainDisplay.flatMap { desk.shown[$0.id] }`.

## Risks

- Tests comparing whole states (`state == before`) may see `focusedDisplay` differ after an activation, a `.down` or a switch. If one does, that is a conflict with "no assertion changed": reported, not papered over.
- The manual smoke suite needs the installed app on the real Mac; not run here.

## Conflict found while building (refused)

Two criteria cannot both hold:

- "It is set by every pointer `.down`, with or without a window under the cursor, to the display under the location" (and the SW-20 test criterion).
- "No behaviour change: existing tests change only by these renames, with no assertion changed".

Two existing tests build a fresh first-launch state (`focusedDisplay` nil), press and release the mouse on the main display, and assert `state == before`:

- `Tests/KokoCoreTests/DragTrackerTests.swift:160-171` "a click without a move changes nothing"
- `Tests/KokoCoreTests/DropTests.swift:268-277` "a free drop that leaves the window's centre off the main display records nothing"

The `.down` makes `focusedDisplay` the main display, so the states differ by that one transient field and both tests fail. With the `.down` setter disabled they pass (checked); every other targeted suite passes with the setters in place. Making them pass needs one of these, each a choice the Issue does not make:

1. Change the two tests' expectation: compare `state` with `before` with `focusedDisplay` set to the main display (an assertion change).
2. Have the first launch set `focusedDisplay` to the main display (a setter the Issue does not list; a relaunch still starts at nil).
3. Leave `focusedDisplay` out of `WorkspaceState`'s `==` (contradicts the Issue's own reason for blanking it in `persistedPart`, and hides it from every whole-state assertion).

State of the branch: the renames are done and green (commit `refactor(core): every workspace read and switch names its display`); the setters and the new tests are in the `wip:` commit, with only those two tests failing. Not done: `docs/spec/persistence-and-recovery.md` and the Comments' call-site list.

## Resolution

The owner took option 1 (Issue criterion amended on main at 2371a1e): the two tests compare with `before` whose `focusedDisplay` is the main display. Nothing else changes.
