# 10: A zone layout follows its workspace to any display

**What to build:** Owner decision 2, step 2 begins (owner question 6). A workspace has one zone layout per display configuration, not one per display, and carries it to whichever display shows it. Line numbers below are from main at 9320820; Issues 02-09 move them, and Issue 06 already removed the layout swap.

Model and migration:
- `Arrangement.zoneLayouts: [DisplayID: ZoneLayout]` (`Sources/KokoCore/Workspace/Arrangement.swift:4`) becomes one optional `zoneLayout: ZoneLayout?`.
- Add step v2→v3 to `RuntimeStateCodec.migrations` (`Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:13`). For each arrangement it keeps one entry of `zoneLayouts`. In the current configuration that is the entry of the `displays` element with isMain. In any other configuration, or when main has no entry, it is the entry with the lowest `uuid#index` key, so the step is deterministic. An empty map gives no layout.
- A `.zone(id, display)` placement whose zone is in the kept layout keeps its id. Its display becomes informational.
- In the current configuration only, a zone placement into a dropped layout becomes a free placement at its window's frame (the shown frame, else lastShown, read from `windows`) on that window's display. Window frames belong to the current configuration, so in any other configuration such a placement is removed, and the member is placed like a member with no placement when that configuration is next shown. A member with no window keeps its zone placement, which resolves to nothing, as a missing zone does today (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:166`, with the lastShown fallback on line 134).

Resolution:
- `frame(of:in:on:)` (`WorkspaceState+Switch.swift:163-171`) resolves a zone against the arrangement's one layout and the visibleFrame of the display passed in, which is the display showing the workspace (Issue 02).
- `mintDefaultArrangement()` (lines 95-103) mints Halves (`BuiltInTemplates.defaultName`) as the workspace's layout, for new workspaces and first launch.
- Seeding an unseen configuration (`WorkspaceState+DisplayChange.swift:91-100` on main, per DisplayID after Issue 06) copies the one layout and keeps its ids.

Every reader of `zoneLayouts` changes. On main these are:
- `WorkspaceState+BuildMode.swift:9-12` (`activeZonesOnMainDisplay`, which Engine+Templates reads at `Sources/KokoPlatform/Engine/Engine+Templates.swift:8`, `:19`, `:64`; it keeps its name until Issue 12) and `:39-72` (`chooseTemplate(_:on:)`). `chooseTemplate` replaces the arrangement's one layout and remaps every `.zone` placement by zone id whatever display it names. Today it matches `case .zone(let id, display)` (`:53`), so a member snapped while the workspace was on the other display would keep pointing at a dropped zone.
- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:98-100`, `:125`, `:129` (moveDividers, which also matches `.zone(id, main.id)` on lines 99 and 129; Issue 07's guard keeps it to windows on the main display until Issue 13) and `:147-154` (`mainDisplayZones`).
- `Sources/KokoCore/ReadModel/ReadModel.swift:112-116`: a zone's `display` becomes the display showing the workspace, or `null` for a hidden one. The read model's shape is unchanged, so its schemaVersion stays 2.
- `WorkspaceState+DisplayChange.swift:91-100` (seeding).
- The `Arrangement(zoneLayouts: [:], placements: [:])` defaults in `WorkspaceState+Activated.swift:96`, `WorkspaceState+BuildMode.swift:44`, `WorkspaceState+Delete.swift:31`, `WorkspaceState+Membership.swift:18`, `WorkspaceState+Send.swift:44` and `WorkspaceState+Switch.swift:75`.
- `WorkspaceState+Cycle.swift:15-18` compares the whole `.zone(id:display:)` value, so two members in the same zone placed from different displays would not stack. It compares zone ids only.

`FocusBorderModel` only checks that a placement is `.zone` (`Sources/KokoCore/Drag/FocusBorderModel.swift:20`), so it does not change here.

On screen: snapping is still main-only (Issue 11). In arrangement B (AW2724HF main) the main display's workspace has its zones again, which closes the Issue 06 gap.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift, Sources/KokoCore/Drag/, Sources/KokoCore/BuildMode/, Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoPlatform/Engine/Engine+Templates.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/EnginePointerTests.swift, docs/spec/zones-drag-and-snap.md, docs/spec/persistence-and-recovery.md, docs/adr/0010-a-workspace-per-display.md

**Blocked by:** 08, 09

**Status:** ready-for-agent

**Notes:**

- Owner question 6 applies. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- The v2→v3 step is one-way, documented like the v1→v2 step of Issue 02: rolling back to an Issue 02-09 build sets state.json aside and loses every workspace. No backup file.
- ADR-0005 writes state before effects, so a bad migration is durable on first launch. That is why a real v2 fixture is required. Capture it from the owner's Mac with Issues 02-09 installed and both displays connected: zoned windows on the MacBook, free windows on the AW (snapping on the AW only comes in Issue 11), one workspace switched onto the AW whose zone placements name the MacBook, and the AW-alone configuration from a lid close. Anonymise titles and bundle ids that are not needed. It is a raw string literal in `Tests/KokoCoreTests/Support/`, like Issue 02's v1 fixture (`Package.swift` declares no test resources). If it is not in the repo when this Issue starts, set Status to ready-for-human and ask the owner for the capture.
- An arrangement with two layouts is reachable in v2: arrangements A and B are one display configuration, so a workspace created or built in arrangement B gets a layout keyed to the AW next to its MacBook one. The two-layout cases are covered by a synthetic v2 fixture, since the owner's capture may not hold one.
- Zone ids are minted from one global counter (`ZoneLayout(copying:ids:)`), so a zone id names one zone across every layout. Dropping a layout never makes a kept placement point at the wrong zone.
- Multiple displays: zones follow their workspace to either display from this Issue, but snapping, the overlay and divider resize are still on the main display only. Status after it: core-tested on fixtures A, B and lid closed; `scripts/smoke.sh zones` smoke-checked in A and B by the owner.

- [ ] Test first (SW-20): RuntimeStateCodecTests migrates the real v2 state.json fixture to v3. The main display's layout is kept for the current configuration, every zone placement into the kept layout still resolves, the workspace switched onto the AW resolves its zones in the AW's visibleFrame, and workspaces, members and windows are otherwise unchanged.
- [ ] Test first: the step on a synthetic v2 file whose arrangements have no layouts, one layout, two layouts in the current configuration (main's wins, the other display's zone placements become free placements), and two layouts in a configuration that is not the current one (the lowest key wins, placements into the dropped layout are removed); a v3 round trip encodes and decodes the same state.
- [ ] Test first: a workspace whose one layout was chosen in arrangement B (the AW2724HF main) gives the same zone fractions in the MacBook's visibleFrame when that workspace is later shown on the MacBook; no per-display layout is consulted.
- [ ] Test first: `chooseTemplate` replaces the workspace's one layout and moves a member placed `.zone(id, AW)` to the overlapping new zone while the workspace shows on the MacBook.
- [ ] Test first: ReadModelTests: a zone's `display` is the key of the display showing its workspace, `null` for a hidden workspace, and schemaVersion is still 2.
- [ ] Test first: `activeZonesOnMainDisplay` (name unchanged) returns the rects of the one layout of the workspace shown on main.
- [ ] Test first: after a lid close, the AW-alone configuration resolves the MacBook workspace's zones on the AW (the seeded arrangement keeps the layout's ids).
- [ ] Test first: in arrangement B, the main display's workspace has zones, and the Issue 06 test that pinned the gap is replaced, not weakened.
- [ ] Test first: a new workspace and first launch get one Halves layout; cycleZone stacks members of the same zone whatever display their placement names.
- [ ] UserTemplatesTests change only their setup (`zoneLayouts[display.id]` becomes `zoneLayout`, `Tests/KokoCoreTests/UserTemplatesTests.swift:22` and `:25`); every assertion is unchanged.
- [ ] docs/spec/zones-drag-and-snap.md and docs/spec/persistence-and-recovery.md state the one layout per workspace and configuration, schema 3 and its migration, each with its multi-display status.
- [ ] Manual check after install over the Issue 09 state (owner; recorded in Comments): existing snapped windows stay in their zones after a switch and after arrangement A→B→A; `scripts/smoke.sh zones` passes in A and B; `koko state` succeeds.
- [ ] The typecheck check and the full suite pass.

## Comments
