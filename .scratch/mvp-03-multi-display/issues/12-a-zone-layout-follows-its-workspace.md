# 12: A zone layout follows its workspace to any display

**What to build:** Owner decision 2, step 2 begins (owner question 6). A workspace has one zone layout per display configuration, not one per display, and carries it to whichever display shows it. Line numbers below are from main at 9320820; Issues 02-11 move them, and Issue 07 already removed the layout swap.

Model and schema (no migration, owner 2026-11-21: `state.json` starts from zero):
- `Arrangement.zoneLayouts: [DisplayID: ZoneLayout]` (`Sources/KokoCore/Workspace/Arrangement.swift:4`) becomes one optional `zoneLayout: ZoneLayout?`.
- Add step v2→v3 to `RuntimeStateCodec.migrations` (`Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:13`) that converts nothing: it throws `RuntimeStateError.unsupportedSchemaVersion(2)`, as Issue 02's v1→v2 step does. A v2 file is set aside as `state.json.bad` and koko runs a first launch; `settings.json` is untouched.

Resolution:
- `frame(of:in:on:)` (`WorkspaceState+Switch.swift:163-171`) resolves a zone against the arrangement's one layout and the visibleFrame of the display passed in, which is the display showing the workspace (Issue 02).
- `mintDefaultArrangement()` (lines 95-103) mints Halves (`BuiltInTemplates.defaultName`) as the workspace's layout, for new workspaces and first launch.
- Seeding an unseen configuration (`WorkspaceState+DisplayChange.swift:91-100` on main, per DisplayID after Issue 07) copies the one layout and keeps its ids. Every zone placement keeps its id, and Issue 07's two per-display branches (copy a gone display's layout onto main when main has none; turn its zone placements into free placements when main already has a layout) go. Free placements map as before.

Every reader of `zoneLayouts` changes. On main these are:
- `WorkspaceState+BuildMode.swift:9-12` (`activeZonesOnMainDisplay`, which Engine+Templates reads at `Sources/KokoPlatform/Engine/Engine+Templates.swift:8`, `:19`, `:64`; it keeps its name until Issue 14) and `:39-72` (`chooseTemplate(_:on:)`). `chooseTemplate` replaces the arrangement's one layout and remaps every `.zone` placement by zone id whatever display it names. Today it matches `case .zone(let id, display)` (`:53`), so a member snapped while the workspace was on the other display would keep pointing at a dropped zone. Until Issue 14, `chooseTemplate` acts only when its display is the main display; any other display changes nothing, like an unknown one (`BuildModeTests:211`). With one layout, `chooseTemplate(_:on: AW)` would replace the main workspace's only layout and restore its windows at frames in the AW's visibleFrame, and RandomEvents sends a non-main display 20% of the time (`Tests/KokoCoreTests/Support/RandomEvents.swift:194-198`).
- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:98-100`, `:125`, `:129` and `:147-154` (`mainDisplayZones`). `moveDividers` reads the one layout and matches zone placements by id whatever display they name: `case .zone(let id, _)` at `:99` and `:129`, which match `.zone(id, main.id)` today. Otherwise a member placed `.zone(id, AW)` (snapped in B, or switched onto the AW) would turn a resize into a free placement, and its neighbours would not be restored. Issue 09's guard still keeps `moveDividers` to windows on the main display until Issue 16.
- `Sources/KokoCore/ReadModel/ReadModel.swift:112-116`: a zone's `display` becomes the display showing the workspace, or `null` for a hidden one. That changes the field's meaning, so `ReadModel.currentSchemaVersion` becomes 3, and docs/spec/koko-state.md and the golden say so.
- `WorkspaceState+DisplayChange.swift:91-100` (seeding).
- The `Arrangement(zoneLayouts: [:], placements: [:])` defaults in `WorkspaceState+Activated.swift:96`, `WorkspaceState+BuildMode.swift:44`, `WorkspaceState+Delete.swift:31`, `WorkspaceState+Membership.swift:18`, `WorkspaceState+Send.swift:44` and `WorkspaceState+Switch.swift:75`.
- `WorkspaceState+Cycle.swift:15-18` compares the whole `.zone(id:display:)` value, so two members in the same zone placed from different displays would not stack. It compares zone ids only.

`FocusBorderModel` only checks that a placement is `.zone` (`Sources/KokoCore/Drag/FocusBorderModel.swift:20`), so it does not change here.

On screen: snapping is still main-only (Issue 13). In arrangement B (AW2724HF main) the main display's workspace has its zones again, which closes the Issue 07 gap.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift, Sources/KokoCore/Drag/, Sources/KokoCore/BuildMode/, Sources/KokoCore/Zones/ZoneLayout.swift, Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoPlatform/Engine/Engine+Templates.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/EnginePointerTests.swift, docs/spec/zones-drag-and-snap.md, docs/spec/persistence-and-recovery.md, docs/spec/koko-state.md, docs/spec/displays.md, docs/spec/build-mode-and-templates.md, GLOSSARY.md

**Blocked by:** 10, 11

**Status:** ready-for-agent

**Notes:**

- Owner question 6 applies. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- The v2→v3 step refuses, like Issue 02's v1→v2 step: an Issue 02-11 state starts from zero, by owner decision. An Issue 02-11 build likewise sets a v3 file aside. No backup file.
- Zone ids are minted from one global counter (`ZoneLayout(copying:ids:)`), so a zone id names one zone across every layout. Dropping a layout never makes a kept placement point at the wrong zone.
- Schema 3 changes existing tests in form, not in meaning, and the Comments list each changed assertion: Issue 02's `[0, 1, 3, 99]` becomes `[0, 1, 2, 4, 99]` (1 and 2 are refused by their steps); key assertions on `zoneLayouts` (for example `FirstLaunchTests:23` and `:45`, `RuntimeStateCodecTests:126-127` and `DisplayChangeTests:264`, among about 20 test files that read it) become presence checks on `zoneLayout` with the same rects.
- Docs this Issue makes wrong: `docs/spec/koko-state.md:17` (zones "display by display"), `docs/spec/displays.md` (the arrangement-B gap, and the stale-key text at `:266`), `docs/spec/build-mode-and-templates.md:177`, the doc comment at `Sources/KokoCore/Zones/ZoneLayout.swift:1` ("on one display"), and `GLOSSARY.md`: Zone layout is one per display configuration, carried to whichever display shows the workspace (not "its own copy per display"); Arrangement holds "the workspace's zone layout" (not "the zone layout of each display"); Switch says "its zone layout".
- Multiple displays: zones follow their workspace to either display from this Issue, but snapping, the overlay and divider resize are still on the main display only. Status after it: core-tested on fixtures A, B and lid closed; `scripts/smoke.sh zones` smoke-checked in A and B by the owner.

- [ ] Test first (SW-20): RuntimeStateCodecTests shows that a v2 file is undecodable with `unsupportedSchemaVersion(2)` and that a v3 state round-trips with one `zoneLayout` per arrangement; EngineRuntimeStateTests shows that a v2 `state.json` is set aside and a first launch runs.
- [ ] Test first: a workspace whose one layout was chosen in arrangement B (the AW2724HF main) gives the same zone fractions in the MacBook's visibleFrame when that workspace is later shown on the MacBook; no per-display layout is consulted.
- [ ] Test first: `chooseTemplate` replaces the workspace's one layout and moves a member placed `.zone(id, AW)` to the overlapping new zone while the workspace shows on the MacBook. `chooseTemplate(_, on: AW)` returns `[]` and leaves every layout as it was.
- [ ] Test first: ZoneResizeTests: a resize in the MacBook's workspace whose members are placed `.zone(_, AW)` moves the divider and restores the neighbours.
- [ ] Test first: ReadModelTests: a zone's `display` is the key of the display showing its workspace, `null` for a hidden workspace, and schemaVersion is 3.
- [ ] Test first: `activeZonesOnMainDisplay` (name unchanged) returns the rects of the one layout of the workspace shown on main.
- [ ] Test first: after a lid close, the AW-alone configuration resolves the MacBook workspace's zones on the AW (the seeded arrangement keeps the layout's ids).
- [ ] Test first: in arrangement B, the main display's workspace has zones, and Issue 07's test "snap in arrangement B reads only a layout keyed to the AW, and a workspace with no AW layout shows no zones there" is replaced, not weakened.
- [ ] Issue 07's seeding tests are rewritten for one layout, not weakened, and the Comments name each one.
- [ ] Test first: a new workspace and first launch get one Halves layout; cycleZone stacks members of the same zone whatever display their placement names.
- [ ] UserTemplatesTests change only their setup (`zoneLayouts[display.id]` becomes `zoneLayout`, `Tests/KokoCoreTests/UserTemplatesTests.swift:22` and `:25`); every assertion is unchanged.
- [ ] docs/spec/zones-drag-and-snap.md, docs/spec/persistence-and-recovery.md, docs/spec/koko-state.md, docs/spec/displays.md, docs/spec/build-mode-and-templates.md, `GLOSSARY.md` and the `ZoneLayout.swift` doc comment state the one layout per workspace and configuration, schema 3 and its migration, and read-model schema 3, each spec behaviour with its multi-display status.
- [ ] Manual check after install over the Issue 11 state (owner, docked in arrangement A; recorded in Comments): first copy `state.json` aside by hand (a step of this check, not a product backup). Existing snapped windows stay in their zones after a switch and after arrangement A→B→A; `scripts/smoke.sh zones` passes in A and B; `command koko state` succeeds.
- [ ] The typecheck check and the full suite pass.

## Comments
