# Issue 22 discovery: a click on a display's bare desktop makes it the focused display

Base: main at 34d77a3. The mouse-down is right (`WorkspaceState+Pointer.swift:12-15` sets `focusedDisplay` to the AW); a reading that names T3 Code's window after it moves the focus back, and Finder's final activation names no tracked window, so nothing moves it to the AW again.

## Cause (two paths, not probed on the real Mac)

After the click, every reading that names T3 Code's window takes the focus back to the MacBook: `activate` branch 1 (`WorkspaceState+Activated.swift:35-39`) and the observation's frontmost take (`WorkspaceState+Observed.swift:429-437`, Issue 21). Two traceable ways one arrives:

1. A scan that reads `NSWorkspace.frontmostApplication` before macOS reports Finder in front (`LiveWindowSystem.swift:55-57`): asked by Finder's own focus change, or by the mouse-up (`PointerService.swift:94`), it names T3 Code and its window. Finder's activation already cleared `focusedWindow`, so the frontmost take and the post-scan activation both set the MacBook.
2. T3 Code (Electron) posting a focus change for its own window after it lost the keyboard, as Chrome did in the background in Issue 21's probe: `LiveObservationTriggers.swift:97-101` sends it as an activation at once.

Both end with the scan of the last trigger, whose activation names the app really in front: Finder with no window. That changes `focusedWindow` only (`activate`'s untracked branch), so the MacBook stays focused. With Finder or koko in front before the click, nothing names a tracked window afterwards; with a window clicked, the final activation names it. That is why only this case fails. No probe was run here (it needs clicks on the owner's desk); the manual check after install confirms it.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState.swift:29-34`: new transient `desktopClickDisplay: DisplayID?` and the doc of `focusedDisplay`; `RuntimeState/RuntimeStateChange.swift:23-29` drops it from the persisted part.
- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:12-15`: a mouse-down sets it to its display over the bare desktop, nil over a window.
- `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:30-34`: an activation naming no tracked window puts `focusedDisplay` back on it.
- `WorkspaceState+Switch.swift` (`switchDesk`, `newWorkspace`, `cancelNewWorkspace`), `+DisplayChange.swift:59`, `+Relaunch.swift:42`: a switch, the display going away and a relaunch clear it.
- `Tests/KokoPlatformTests/EngineEveryDisplayTests.swift`: the SW-20 test. `Tests/KokoCoreTests/FocusedDisplayTests.swift`: core rows.
- `docs/spec/switching-and-show-all.md:34-40` (rule, known limitation, evidence) and the multi-display list.

## Plan

1. Engine test first (arrangement A, loop running, as `work/18` and `work/21`): T3 Code's window 11 in Workspace 1 on the MacBook, focused; GitHub Desktop's window 21 in Workspace 2 on the AW; empty hidden Workspace 3. A mouse-down at (1582,-105) with no window and the mouse-up's `requestScan()`, then rows: (1) Finder's focus change with the frontmost still T3 Code's window, then NSWorkspace's activation with Finder in front and no window; (2) NSWorkspace's activation and Finder's focus change, then T3 Code's late focus change naming window 11. ⌃⌥⌘3 shows Workspace 3 on the AW only. See both fail. Commit.
2. Core rows in `FocusedDisplayTests`, then the fix. Green. Commit.
3. Docs. Targeted checks. Commit.

## Prior art

`work/18` (`EngineEveryDisplayTests` "⌘Tab to a parked window…", `settle`, `requestScan(thenActivate:)`), `work/21` (`runningEngine`, `settle(_:)`), `FocusedDisplayTests` `desk()`/`pointerDown`.

## Defaults taken

- The fix is in the core, not the platform: whatever reading comes late, the last one names the app in front, so the desktop click wins back at that point. A platform filter would depend on which of the two paths it is, which no probe has settled.
- The click's display comes back on every activation of no tracked window until the next mouse-down or switch, or until that display goes away: after ⌘Tab to T3 Code, ⌘Tab to Finder with no window focuses the AW again (owner answer 2: the display last clicked when no window has the keyboard). koko's own activation after a switch to an empty workspace keeps the switch's display, since the switch clears it.
- The manual check after install (4 runs, `scripts/smoke.sh displays` in A and B) is deliver's or the owner's step, not run here.

## Risks

- Between the late reading and the final scan, `focusedDisplay` is the MacBook for tens of ms; a hotkey in that window still switches the MacBook.
- Multi-display status: two-display behaviour, Engine-tested on arrangement A; hand check open.
