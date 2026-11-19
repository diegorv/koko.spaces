# Issue 01 discovery

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:199-200`: `refresh`, shown branch, before the `.leaves` line.
- `Tests/KokoCoreTests/ObservedTests.swift`: one SW-20 table test in `// MARK: Displays`, after the test at :177 (which stays unchanged).
- `.scratch/mvp-01-one-display/spec.md:264`: the `observed` row gets the exception clause.
- The Issue file: the tolerance's value under Comments.

## Plan

1. Test first: `@Test(arguments:)` over rows (bundle id, top-left, isMinimized, stays?). Window 12 is 600 x 400; its top-left at (1511, 981) puts its centre at (1811, 1181) on `Fixtures.sideDisplay`. Rows: Terminal at (1511, 981) stays; Zoom (`us.zoom.xos`) at (1512, 982) stays; Terminal one point past the tolerance leaves; Terminal at the park point but minimized leaves. Stays asserts the same key, member, placement and visibility as before; leaves asserts the window, member and placement are gone (as the test at :177 does). Run it, see the two stays rows fail.
2. Fix: an internal `isAtParkPoint(_:topLeft:on:)` on `WorkspaceState` comparing the observed top-left with `parkPosition(of:on:)` per axis within `parkPointTolerance`, a named static constant. `refresh` returns `.stays` when the window is not left alone and is at its park point; that path adopts no frame.
3. Spec row and Issue Comments; targeted checks.

## Prior art

- `ObservedTests.swift:177` (window centred on another display leaves) for the setup and assertions.
- The state for the Zoom row is built with `Fixtures.launchedState` and `Fixtures.app(pid:bundleID:windows:)`, like `twoTerminalWindows`.

## Defaults taken

- Tolerance: 2 points per axis (|dx| <= 2 and |dy| <= 2). A guess until Issue 05 measures it.
- The constant is `package` so the test's "just outside" row is computed from it (park point + tolerance + 1) and keeps meaning "just outside" when Issue 05 tunes it; the function stays internal, as the Issue says.
- "Left alone" is read after `refresh` takes the candidate's left-alone state, so a window minimized in this observation leaves, as today.

## Risks

- A window the user drags so its top-left lands within 2 points of the park point, centred on another display, now stays. Unlikely by hand; accepted by the Issue.
- Not covered (per the Issue): a restore in flight after a display change (Issue 02), a Dock change that moves the park point.
