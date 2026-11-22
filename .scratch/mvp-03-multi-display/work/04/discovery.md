# Issue 04 discovery: windows on every display are members with free placements

Base: main at 7a0ef34 (Issue 03 merged). Same work pattern as `work/03`; only what differs is listed. The Engine is display-agnostic (no main-only filter in `Sources/KokoPlatform`), so the change is core, tests, smoke scripts and docs.

## Files that change (core)

- `Workspace/WorkspaceState+Membership.swift:6-21` `joinActiveWorkspace` becomes `joinWorkspace(shownOn:)`: member of the workspace shown on that display, `display` and the free placement name it.
- `+Observed.swift:118-124` newcomers join on the display holding their centre; `:226-242` `followComebacks` in place = shown with workspace shown anywhere, or parked with workspace hidden; switch only for a shown member of a hidden workspace; fallback re-asserts every display. `:299-321` `refresh`: frame follows on the window's own display; "another display" = not `TrackedWindow.display`.
- `+Handle.swift:88-113` first launch: assign displays first, then every managed window joins its display's workspace.
- `+Relaunch.swift:55-86` `takeVisibilities` on any connected display (sets `display`); forget shown members centred on a display other than the one showing their workspace; end with rescue + every display re-asserted.
- `+Switch.swift:145-200` `assertDesk(on:)` per display (restore members parked or shown elsewhere at the mapped placement, set `display`; park only windows shown on D whose workspace is hidden, at main's corner); new `reassertEveryDisplay()` used by switch, new, cancel, delete, build mode, comeback, relaunch; `frame(of:in:on:)` maps a free frame centred on another connected display proportionally (math shared with `+DisplayChange.swift:66-78`).
- `+DisplayChange.swift:44-51` every non-main connected display's `shown` entry is dropped (interim: hides the AW's workspace on any change); `:110-115` stored free placements moved onto main get `display: main`.
- `+Activated.swift:40-48` branch 4 needs a hidden owner; bring-in maps its frame onto main and sets `display`.
- `Drag/WorkspaceState+Pointer.swift` grab over a shown member of any shown workspace; drop uses the owner workspace, the window's own display for the cross-display and free-drop checks; snap, divider and highlight only when the window's display is main. `Drag/ZoneOverlayModel.swift:20-26` same gate.
- `Invariant.swift`, `+Invariants.swift` invariant 8 → `windowsOnAConnectedDisplay`; 4 per display, skipped while `isDeskReassertPending`; invariant 10 removed.

## Tests

- New `MemberOnEveryDisplayTests.swift` (fixtures A and B, one test per criterion). Replace the five main-only tests named in the Issue's Notes; add the InvariantTests "checker reports" cases; ZoneOverlayModelTests for an AW drag; RandomSequenceTests guard counter `newcomersOnAnotherDisplay`; RandomEngineRun puts windows and the pointer on any display, drawing the display from a second SplitMix64.
- Prior art: `OtherDisplayWorkspaceTests.desk`, `OwnerDisplayChangeTests.ownerDesk`, `DropTests`, `LeftAloneComebackTests`, `RelaunchTests`.

## Defaults taken

- Fixtures: Issue 03's Comments hold no pasted visibleFrames, so the estimates stay and the Issue's Comments say so.
- Every re-assert covers every connected display (same effects as main alone whenever the invariants hold, since the AW pass then finds nothing).
- A test that needs a hidden workspace holding AW placements builds it by hiding the AW's workspace in the state (no event reaches it while the interim display rule maps frames onto main).

## Risks

- Existing fixture-A tests and random seeds may shift; guard counters must stay > 0.
- Smoke scripts need the real Mac; only syntax-checked here.
