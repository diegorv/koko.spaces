# Issue 10 discovery: a closed Chrome window leaves its workspace

## Reproduced (agent, owner's Mac, arrangement A, koko from ~/Applications, 2026-11-22)

- Before any step: Chrome running, `count windows` 0, CG listed 381337 "about:blank" at (0,87,1470,803), not in the `optionOnScreenOnly` list (no `kCGWindowIsOnscreen` key), Chrome's AX `windows` empty, and `koko state` still had it in workspace 1 (free, shown).
- Chrome's last window closed by its close button (AX press), and by AppleScript `close window 1`: the same, 5 s later. The id stays until Chrome opens another window, which releases it.
- A window that is not Chrome's last, closed by its close button: its id leaves the CG list and koko drops it (works today).
- ⌘W through System Events did not reach Chrome (the window stayed); not retried, the manual check covers it.
- Chrome posts `kAXUIElementDestroyedNotification` for the window (0.7-0.9 s after the press); at that moment the id is already off the on-screen list and AX lists 0 windows, so the scan koko asks for then sees the ghost.

Signal koko trusts: the app answered (`.answered`), its answer leaves the window out, and CoreGraphics lists the id off screen. A parked window has a one-point sliver on screen (ADR-0003) and its app lists it; an AX answer that leaves out a window still on screen keeps it (existing rule and test).

## Files that change

- `Sources/KokoCore/Events/WindowListEntry.swift`: `isOnScreen: Bool` (init default `true`).
- `Sources/KokoPlatform/WindowSystem/WindowListReader.swift:28-35`: read `kCGWindowIsOnscreen` (missing means off screen).
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:52-54` (`Decision.gone` doc), `:105-109` (`goneWindows`): also gone when listed off screen, its app answered without it, and it was not left alone. It then feeds the tab-swap pairing like any gone window.
- `Tests/KokoCoreTests/Support/Fixtures.swift:99-103`: `listed(_:pid:bounds:isOnScreen:)`.
- `Tests/KokoCoreTests/ObservedTests.swift` (Opening and closing), `Tests/KokoPlatformTests/WindowListReaderTests.swift`.
- `docs/spec/windows-come-and-go.md`: "Closing a window drops it from its workspace" (rule, evidence), Open points.

## Plan

1. Reader test: the on-screen flag is read, an entry without it is off screen → fails to compile/fails; add the field and the read → passes.
2. Core test (Chrome, two windows: one parked in workspace 1, one shown in workspace 2 closed: listed off screen, missing from the answer) → fails today; the shown one leaves its workspace and placements, the parked one stays → passes after the rule.
3. Core test: a left-alone window (app hidden) listed off screen and missing from the answer keeps its membership.
4. Spec, then targeted checks.

## Prior-art tests

`ObservedTests."a window whose app terminated leaves its workspace even while CoreGraphics still lists it"` (`alsoListed`), `parkedTerminalWindow()` and `parkPoint` in `ObservedTests`, `"a window missing from an app's answer but still in the CoreGraphics window list keeps its membership and placement"` (stays as the on-screen case).

## Risks and defaults

- Windows on another macOS Space are off screen for CG and may be missing from AX (spec, eligibility "Open points"): they would now be forgotten when you switch native Spaces, and rejoin as new windows on return. Not checked; koko does not support native Spaces (ADR-0003). Left-alone windows (minimized, hidden app, native fullscreen) are exempt, so a fullscreen window's own Space is safe.
- AeroSpace trusts the AX answer alone (`refresh.swift`, `refreshAllAndGetAliveWindowIds`), so it already treats this case as closed; koko's rule is narrower.
- The 2 s id check compares ids only: the ghost keeps its id, so the check never asks for a scan for it. The destroyed notification does. Default taken: no change to the check.
- The ghost's eligibility sighting stays until CG drops the id (harmless: AX never lists it again).
- Other Chromium/Electron apps not probed. Manual check after install is not this step's.
