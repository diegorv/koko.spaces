# 05 discovery: an accordion zone

The Issue's Notes name every file; Issues 06 and 01 moved the lines, names hold (main at 7f3d39e).

## Files that change

- Types: new `Zones/AccordionDirection.swift`, `Zones/TemplateAccordion.swift`, `Zones/AccordionPadding.swift`, `Zones/ZoneGeometry+Accordion.swift`; `Zones/Zone.swift:2-10`, `Zones/Template.swift:4-12` (hand-written Codable), `Zones/ZoneLayout.swift:12-14`, `Workspace/Arrangement.swift:21` (`replaceZones(with:accordions:ids:)`), `Settings/VariantDefinition.swift`.
- Core: new `Workspace/WorkspaceState+Accordion.swift` (`accordionStack`, `zoneFrame`, `accordionLayouts`, `relayoutAccordions`, `setAccordion`, `setAccordionPadding`); `WorkspaceState.swift` (transient `accordionPadding`); `WorkspaceState+Handle.swift:7-94` (snapshot around the switch, padding before launch, firstLaunch keeps it); `WorkspaceState+Relaunch.swift:41` (keeps it); `WorkspaceState+Switch.swift:198,255-263` (`frame(of:window:in:on:)`); `WorkspaceState+Variants.swift:69`; `WorkspaceState+BuildMode.swift:9-12,56-81` (`activeAccordionsOnBuildDisplay`, template marks); `WorkspaceState+Zone.swift:29-37` (`snap` via `zoneFrame`); `Drag/WorkspaceState+Pointer.swift:151-160` (keep the mark through a divider move, `zoneFrame`); `WorkspaceState+VariantDefinitions.swift` (marks out and back); `Events/Event.swift` (two cases); `RuntimeState/RuntimeStateCodec.swift:25-29` (schema 5).
- Settings: `UserSettings.swift`, `UserSettings+Codable.swift`, `UserSettings+Templates.swift:21-47`; `KokoPlatform/Settings/SettingsField.swift`.
- Engine: `Engine+Launch.swift:27`, `Engine+Settings.swift` (`setAccordionPadding`, restore defaults), `Engine+Templates.swift:19,64`.
- Projections and UI: `BuildModePanelModel.swift`, `ZoneOverlayModel.swift`, `ReadModel.swift` (schema 4), `SettingsWindowModel.swift`, `BuildModePanelView.swift`, `SettingsWindowView.swift`, `ZoneOverlay.swift:127-150`.
- Docs: the nine spec files and `GLOSSARY.md` the Issue lists.

## Plan (each step test-first, one commit)

1. Geometry and types: `ZoneGeometryTests` (accordionFrame table), `SettingsCodecTests` (template accordions, padding), `RuntimeStateCodecTests` (schema 5).
2. Core pass and mark: new `AccordionZoneTests` (mark, join, focus, every exit, per display, padding, relaunch); `CycleZoneTests`, `PutInZoneTests`, `ZoneResizeTests` cases.
3. Templates and variants: `UserTemplatesTests`, `UserSettingsTests`, `VariantDefinitionsTests`, `BuildModePanelModelTests`, template choice in `AccordionZoneTests`.
4. Projections: `ZoneOverlayModelTests`, `ReadModelTests`, `SettingsWindowModelTests`.
5. Engine: `EngineSettingsTests`, `EngineTests`, `EngineTemplatesTests`, `EngineRuntimeStateTests`; then the views.
6. `RandomEvents` + `accordionRelayouts` counter. 7. Specs and glossary.

## Prior art

- `TwoDisplayDesk` / fixture A and `PutInZoneTests.desk` for stacks; `DropTests` drag helpers; `ZoneDividerTests` for a divider drag; `LeftAloneComebackTests` for minimize; `EngineTemplatesTests`, `EngineSettingsTests` for the Engine shape; work/01 for variants (only the marks differ).

## Risks and defaults

- Defaults: every "Default taken" in the Issue's Notes, as written.
- The pass inserts its restores before the event's first effect that is not a `.restore` (park, focus, koko's activation), so `Effect`'s "restores, then parks, then focus" order holds; this meets "before the first focus".
- The divider move rebuilt `Zone(id:rect:)` and would drop the mark; it keeps it. Same for every place a `Zone` is rebuilt.
- `Event` gains two cases: the exhaustive switches in `RandomSequenceTests` gain them.
- Manual check on the owner's Mac (install, real apps, smoke suite) is outside this build step.
