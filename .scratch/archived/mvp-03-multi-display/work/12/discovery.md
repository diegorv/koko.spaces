# Issue 12 discovery: a zone layout follows its workspace to any display

Base: main at d1d38ac (Issue 11 merged). Same work pattern as `work/02` (schema step) and `work/07` (seeding); only what differs is listed.

## Files that change (core)

- `Workspace/Arrangement.swift:4-10`: `zoneLayouts: [DisplayID: ZoneLayout]` becomes `zoneLayout: ZoneLayout?` (nil encodes as an absent key).
- `RuntimeState/RuntimeStateCodec.swift:17-19`: second step throws `unsupportedSchemaVersion(2)`; comment says why.
- `Workspace/WorkspaceState+Switch.swift:138-146` `mintDefaultArrangement`: always Halves as the one layout (no main display needed now); `:250-260` `frame(of:in:on:)` reads the one layout, `display` gives the visible frame.
- `+DisplayChange.swift:100-139` `seeded(from:)`: copy the one layout; a zone placement keeps its id and names main when its display is gone (as free placements land on main); free placements unchanged. Issue 07's copy-onto-main and zone→free branches go.
- `+BuildMode.swift:9-12` `activeZonesOnMainDisplay`; `:39-72` `chooseTemplate`: acts only when `display` is main; replaces the one layout; remaps `.zone(id, _)` by id whatever display (placement display kept); restores in main's visible frame.
- `Drag/WorkspaceState+Pointer.swift:115-152` `moveDividers` matches `.zone(id, _)`, reads/writes the one layout; `:174-180` `mainDisplayZones` reads the one layout.
- `+Cycle.swift:15-18`: compares zone ids only.
- `ReadModel/ReadModel.swift:78-87`, `:97-99`, `:117`, `:158-165`: `Zone.display: String?` (encoded `null`), the display showing the workspace; schema 3.
- `Arrangement(zoneLayouts: [:], …)` defaults in `+Membership.swift:19,41,62`, `+Switch.swift:116`, `+Delete.swift:48`, `+BuildMode.swift:48`.
- Doc comments: `Zones/ZoneLayout.swift:1`, `Engine+Templates.swift` unchanged (reads `activeZonesOnMainDisplay`).

## Tests

- New, test first: `RuntimeStateCodecTests` (v2 refused, v3 round-trip, `[0, 1, 2, 4, 99]`), `EngineRuntimeStateTests` (v2 set aside), `DisplayChangeKeepsWorkspacesTests` (B layout gives same fractions on the MacBook; lid close resolves on the AW; arrangement B gap tests replaced), `BuildModeTests` (`.zone(id, AW)` remap; `on: AW` returns `[]`), `ZoneResizeTests` (`.zone(_, AW)` members), `ReadModelTests` (display / null / schema 3), `MainDisplayReadsTests` (`activeZonesOnMainDisplay`), `CycleZoneTests` (stacks across placement displays), `FirstLaunchTests`/`NewWorkspaceTests` (one Halves).
- Rewritten for one layout: Issue 07 seeding test (`seeding an unseen configuration…`), `DisplayChangeTests` seeding and main-change tests; mechanical `zoneLayouts[...]` → `zoneLayout` elsewhere (same rects).
- Prior art: `DisplayChangeKeepsWorkspacesTests` helpers (`launch`, `observe`, `World`), Issue 02's v1 tests.

## Defaults taken

- A zone placement keeps the display it names; seeding maps a gone display to main, as for free placements. Only resolution ignores it.
- `chooseTemplate` keeps each remapped placement's display (only the id changes).
- A workspace minted with no main display gets Halves too (layout is not tied to a display).
- Read model zones are in layout order (one layout), `display` null for a hidden workspace.

## Risks

- About 30 test files change form; random seeds may draw differently (ids minted with no main display). Guard counters checked.
- Manual check (install over the Issue 11 state, A↔B) needs the owner's Mac; not run here.
