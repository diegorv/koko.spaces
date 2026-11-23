> Raw synthesis of the 40-agent review (20 Sonnet surveys, 16 Opus lenses, 3 Opus verifiers, 1 Opus synthesis), 2026-11-23. It was written before the owner answered the questions in `../spec.md`, so its recommendations (live edits, no revert, no holes, panel buttons first, fresh code instead of a Plonk port) and its "Revised Issue 01" draft are superseded where they differ. Its findings with path:line evidence still hold. `open-items.json` holds a second, 20-agent check (10 Sonnet, 10 Opus) of the open items, run with the owner's first answers.

# Review: archived Issue 01, "Zone layout editor"

Subject: `.scratch/archive/mvp-04-edit-and-share/issues/01-zone-layout-editor.md`. Parent spec: `.scratch/archive/mvp-04-edit-and-share/spec.md`. Line numbers are from main at d40d8da.

## 1. Verdict

No, the Issue cannot be built as written. It was written before variants, seats, accordion zones and multi-display build mode existed. It is archived, and archived Issues are not agent-ready (`.scratch/archive/README.md:3`). It also bundles six separate pieces of work into one ticket. Its Esc rule contradicts the global build-mode Esc. Its "this display only" scope is not how layouts are stored. It names no reducer events. Its split and delete-and-heal have no rules a test could check.

The owner wants an editor. The fix is a new feature folder (`.scratch/zone-layout-editor/`) with a spec and a chain of vertical slices. The first slice splits a zone from the build panel's existing zone rows, keeps today's Esc and Done, and edits in place with stable ids.

## 2. Findings

### A. The Issue cannot be picked up as it stands (blocker)

- **It bundles at least six separately testable pieces of work.** These are:
  - new pure geometry (split, heal, neighbour snap, a tiling check);
  - a layout writer that keeps ids;
  - koko's first window that takes clicks;
  - a change to the global Esc;
  - a transient snapshot;
  - a divider drag with no window.

  None of them exists today. The triage record already rated the Issue "bundled". Evidence: `docs/decisions/future-candidates/classify-e1.md:7-13`; `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:40`; `Sources/KokoCore/Workspace/Arrangement.swift:38-59`; `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:36`; `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:14`. Ids: slicing-1, domain-docs-8.
- **It is archived and not in the live format.** The archive ledger still lists 01 as `todo`, but Issue 02 is wontfix (`.scratch/archive/mvp-04-edit-and-share/ledger.md:38-39`; `.../issues/02-save-layout-as-template.md:7`). Live Issues carry Files, Notes with a sha, Rules and a "tests fail first" checkbox (`.scratch/zone-resize/issues/01-divider-geometry.md:3-33`). This Issue has none of them. Ids: domain-docs-1 (scaled down: daily-workflow-gaps 17 and 19 do exist as files), domain-docs-8, staleness-10.
- **"Also needs" can never be met.**
  - mvp-01 #16 is done (`.scratch/mvp-01-one-display/ledger.md:53`).
  - "MVP 02/03" now name archived plans.
  - The MVPs that shipped have no release gate (grep over `.scratch/mvp-02-daily-polish` and `.scratch/mvp-03-multi-display`).
  - mvp-03 rows 17 and 25 are still todo (`.scratch/mvp-03-multi-display/ledger.md:54,62`).

  The real overlaps are with daily-workflow-gaps 17, 18 and 19. All three are `ready-for-agent`, and 16 is done (`.scratch/daily-workflow-gaps/ledger.md:53`). 18 touches `WorkspaceState+Seats.swift` and `docs/spec/build-mode-and-templates.md` (`.../18-...md:7`). 19 changes which zones count as taken (`.../19-...md:7,40`). 17's build-mode marker option is the editor's warning slice (`.../17-...md:59`). Ids: staleness-2, slicing-8 (scaled down: the statuses it gave were wrong).

### B. Esc and Done already mean "leave build mode" (blocker)

- While building, Esc is a global Carbon hotkey bound to `.setBuildMode(false)` (`Sources/KokoCore/Hotkeys/HotkeyBinding.swift:11-14`), and a test pins it (`Tests/KokoCoreTests/HotkeyBindingTests.swift:61-62`). The panel's Done sends the same event (`Sources/KokoSpaces/BuildModePanelView.swift:63`).
- `endBuildMode` keeps every change and returns no effects (`Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:33-38,50-54`).
- `HotkeyService` drops Esc only for a name prompt or a recording row. It knows nothing of an editor (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:19-22,79-90`).
- As written, Esc in the editor leaves build mode and keeps the edits. The Issue's reducer test sends an event and never presses the key, so it would pass anyway.
- The parent spec already logs this as undecided (B17, `spec.md:63`).

Ids: staleness-1, ux-1. Duplicates merged: platform-1, reducer-2, tests-3, domain-docs-4.

### C. No reducer events, and the only layout writer re-mints every id (blocker/major)

- `Event` has no split, delete, editor-open, revert or close case (`Sources/KokoCore/Events/Event.swift:43-53`). ADR-0002 allows changes only through `handle(_:)` (`docs/adr/0002-workspace-state-pure-reducer.md:11`).
- `Arrangement.replaceZones` mints a new id for every zone and remaps placements and seats by overlap (`Arrangement.swift:28-59`). On a 50/50 tie the first zone wins (`ZoneLayout.swift:26-33`). `ZoneLayout(rects:accordions:ids:)` also re-mints ids and re-applies marks by number (`ZoneLayout.swift:19-22`; `TemplateAccordion.swift:1-3`).
- The only writer that keeps ids is the private `moveDividers`, which needs a mouse `Grab` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:129-131`). It rebuilds `Zone(id:rect:accordion:)` in place (`:159`) and restores the windows of changed zones in key order (`:162-177`). `chooseTemplate` has a near copy (`WorkspaceState+BuildMode.swift:79-92`).
- Small correction: `ZoneLayout.zones` is a `var`, which `setAccordion` already mutates in place (`WorkspaceState+Accordion.swift:128`).

Ids: reducer-1, staleness-4, model-fit-2, slicing-3. Duplicates merged: seats-3, templates-3, window-effects-7.

### D. Split has no rules a test can check (blocker/major)

- **No split position or minimum.** The only minimum is `minimumZoneFraction = 0.1`, internal to the divider code (`ZoneGeometry+Divider.swift:9-11`). If a split makes a zone under 0.1, `movingDivider` returns the zones unchanged, so that divider freezes (`:84-88`). A test pins this (`Tests/KokoCoreTests/ZoneDividerTests.swift:92-98`). Ids: model-fit-3, tests-2, ux-3; geometry-edges-1 merged.
- **No rule for which half keeps the id.** `Zone.id` is a `let` (`Zone.swift:3`), and new ids come from `nextIDs.mintZoneID()` (`IDCounters.swift:26-29`). Seats and placements follow the id, so this choice decides where every window and seated app goes. Ids: seats-2, reducer-7, window-effects-4.
- **No zone-order rule.** A zone's number is its index + 1. F1-F9 use it (`WorkspaceState+Zone.swift:4-5,15`), the overlay draws it (`ZoneOverlayModel.swift:52`), and settings.json seats and marks store it (`VariantSeat.swift:13-18`; `TemplateAccordion.swift:1-3`). An insert renumbers every later zone. Ids: model-fit-7, templates-7; ux-11 merged.
- **No accordion rule.** The mark lives on `Zone` (`Zone.swift:8`). The stack is every member placed on that id (`WorkspaceState+Accordion.swift:26-35`). The Issue does not say whether the new half is marked. Marks must stay on each `Zone`, never round-trip through numbers. Ids: accordion-1, accordion-4.
- **The shared edge should come from one value.** This avoids drift past the 0.001 run epsilon (`ZoneGeometry+Divider.swift:45,58-62`). Id: model-fit-10 (overstated, scaled down to an implementation hint).

### E. Delete-and-heal is undefined for flat rectangles (blocker/major)

- **"Its neighbour grows" assumes one neighbour.**
  - Deleting Priority's 0.6 left zone needs both right zones to grow.
  - Deleting Priority's top-right zone can only grow the bottom-right zone.
  - Quarters and the middle of Thirds have two valid sides and no tie rule.
  - Evidence: `BuiltInTemplates.swift:12-25`.
  - Hand-edited layouts (a pinwheel) may have no valid side at all.
  - `movingDivider` is unsafe for heal: it always applies the magnet and grows runs transitively (`ZoneGeometry+Divider.swift:66-80,89`).

  Ids: model-fit-1, tests-1, geometry-edges-2; slicing-5 merged.
- **Deleting the last zone is undefined.** Full has one zone (`BuiltInTemplates.swift:10`). Templates refuse empty lists (`UserSettings+Templates.swift:25,52`). Ids: model-fit-9; geometry-edges-3 merged.
- **Seats of the deleted zone are not covered.** A leftover seat key fails invariant 12 (`Invariant.swift:37`; `WorkspaceState+Invariants.swift:153-168`). Dropping it unseats the app silently (`WorkspaceState+Seats.swift:46-49,88-90`). A `.zone` placement that names a missing zone breaks no invariant: `frame(of:)` returns nil, so the window is silently never restored (`WorkspaceState+Switch.swift:256-262`). Ids: seats-1, reducer-5.
- **The mark rule and merged stacks are not covered.** Merged stacks interleave by window key (`WorkspaceState+Accordion.swift:26-35`). The Issue 05 precedent says marks do not carry over by overlap (`.scratch/daily-workflow-gaps/issues/05-an-accordion-zone.md:64`). Id: accordion-2.
- **There is no delete gesture.** Plain click is already split, so nothing is left for select or delete (Issue lines 5, 7). Id: ux-2.

### F. "This workspace on this display only" is the wrong scope (major)

- A layout belongs to the active variant's arrangement for the current display configuration. It follows the workspace to whichever display shows it. Evidence: `Workspace.swift:30-36`; `Variant.swift:5-7`; `WorkspaceState+BuildMode.swift:9-12,67-76`; `docs/adr/0010-a-workspace-per-display.md:27`. UX-8's per-display copy is marked superseded (`docs/decisions/ux-decisions.md:13`), and the owner rejected a layout per showing display (`.scratch/aeroespace-fork/spec.md:46`). Ids: staleness-3, variants-1, owner-intent-4. Duplicates merged: displays-1, domain-docs-2.
- **An edit does not reach other display configurations.** A configuration seen before keeps its stored layout. Only an unseen one is seeded (`WorkspaceState+DisplayChange.swift:104-121,139-157`; `docs/spec/displays.md:173`). settings.json carries the current configuration only (`WorkspaceState+VariantDefinitions.swift:10-24`). Id: displays-2.
- **The editor cannot reach a variant that is not active or a configuration that is not connected.** Activating a variant restores windows (`WorkspaceState+Variants.swift:70-89`). State keeps frames only for connected displays (`WorkspaceState+DisplayChange.swift:55`). Ids: variants-6, displays-6.
- **"One display" is now the build display, set from the focused display.** Evidence: `WorkspaceState+BuildMode.swift:39-42`; `WorkspaceState.swift:115`. Ids: staleness-11, displays-8.
- **No test covers scope or guards.** Patterns to copy: `Tests/KokoCoreTests/BuildModeTests.swift:287,296,366`; `ZoneResizeTests.swift:126,364`. Id: tests-8.

### G. The Esc snapshot and its session lifecycle are unspecified (major)

- **A variant change while open makes Esc write into the wrong variant.**
  - `arrangements` is a computed view of the active variant.
  - ⌃⌥⌘L and the panel's variant row still work in build mode (`WorkspaceState+Variants.swift:96-103,110-113`).
  - Variants have no id, and a delete shifts the indices (`:153-165`; `Variant.swift:5-13`).

  Id: variants-2; seats-5 merged.
- **New variant and Esc revert work against each other.** `addVariant` copies the live, already-edited arrangement (`WorkspaceState+Variants.swift:115-132`). The spec already names variants as the way back (`docs/spec/build-mode-and-templates.md:121,209`). Id: variants-3.
- **Seats change during the session.** F-n snaps record seats (`WorkspaceState+Zone.swift:12-21,33-41`). Newcomers and reseat change them too (`WorkspaceState+Seats.swift:23-42,57-69`). A layout-only revert leaves seats on removed ids. Id: seats-4.
- **Membership changes during the session.** A blind restore of placements breaks invariant 3 (a member that joined loses its placement) or invariant 11 (a member that left comes back). Evidence: `Invariant.swift:10-11,30-33`; `WorkspaceState+Membership.swift:102-112`. Ids: reducer-4, tests-5.
- **Revert must move windows itself.** Writing the state alone moves nothing. `followMove` updates free placements mid-session (`WorkspaceState+Observed.swift:497-505`). Id: window-effects-5.
- **Where the snapshot lives.** It belongs in a transient field outside `CodingKeys` and blanked in `RuntimeStateChange.persistedPart`, which today does not blank `namePrompt` (`WorkspaceState.swift:55-59`; `RuntimeStateChange.swift:23-33`). Id: reducer-3.
- **Display changes under an open editor.** A plug, an unplug or a lid close can keep build mode on while `currentConfiguration` changes. A test pins this (`Tests/KokoCoreTests/DisplayChangeTests.swift:479-489`; `WorkspaceState.swift:101-103`). Ids: displays-3, tests-9.
- **Relaunch.** Build mode survives a relaunch, but every workspace returns to variant 1 (`WorkspaceState+Relaunch.swift:64-66,90-96`). Id: variants-5.
- **Re-picking a template is not an undo for a hand-drawn layout.** There is nothing to re-pick, and the template path re-mints ids (`Arrangement.swift:38-59`; `docs/spec/build-mode-and-templates.md:209`). Id: templates-2.
- **Cutting revert from the first version is backed by the records.** Evidence: `spec.md:63-64`; `classify-e1.md:13`. Id: slicing-4.
- Scaled down:
  - accordion-5: a snapshot of the ZoneLayout restores marks by construction. Only the test coverage and intent are missing.
  - platform-5: build mode ends by many routes, so the editor must follow state. Accessibility revocation does not end build mode (`docs/spec/build-mode-and-templates.md:195`).
  - ux-9: Esc is all-or-nothing, but that is an owner feature question.

### H. Magnet and precision (major)

- **The magnet is always on, inside `movingDivider`.** It uses `DragTuning.standard.magnetDistance = 0.02` (`ZoneGeometry+Divider.swift:14,18-26,89`; `DragTuning.swift:21,31`). Five ±0.02 bands make 20% of each axis unreachable. The owner's 0.516 lands on 0.5 (`.scratch/aeroespace-fork/hand-test.md:7,23`). The Issue offers no bypass, readout or numeric field, though the owner's old editor had both (`.scratch/aeroespace-fork/work/ui.json:55,112`). Ids: model-fit-4, ux-5. Duplicates merged: owner-intent-2, geometry-edges-4.
- **Stops are display fractions.** The half of a 0.4 column at 0.8 does not snap. A third of it (0.733) is pulled to 0.75 (`BuiltInTemplates.swift:15`). Id: model-fit-5; ux-6 merged.
- **The divider sentence is stale, and "adds the snap" hides a signature change.** zone-resize #01 shipped (a8aaa3e; `.scratch/zone-resize/ledger.md:38`). Window-edge resize is the only caller (`WorkspaceState+Pointer.swift:151`), so a snap added inside the function changes resize too. Ids: staleness-7, model-fit-6.
- **Cross junctions and brick layouts.** In Quarters only the top row moves (`ZoneDividerTests.swift:36-41`). A brick layout can chain a run far, and the clamp then comes from the whole run (`ZoneGeometry+Divider.swift:66-85`). Id: geometry-edges-6.
- **Neighbour-edge snap has no test criterion** (`ZoneDividerTests.swift:66,100`). Id: tests-6.
- **⇧ already means "free, no snap" on drags** (`WorkspaceState+Pointer.swift:88,103`). Hidden modifiers confused the owner in the proof of concept (`docs/decisions/brief.md:38`). Id: ux-4.
- **Float rounding.** 1 − 2/3 ≠ 1/3, so a hand-drawn Thirds never matches the template. The panel's template mark uses exact `==` (`BuildModePanelModel.swift:65`). Id: geometry-edges-7.
- Neighbour snap, both split gestures and the full-screen shape are scope to cut from the first version (`classify-e1.md:11`). Id: slicing-6.

### I. No tiling check, and invariants miss what an editor breaks (major)

- **Stored layouts are never checked for tiling.** Template decode accepts any rects (`Template.swift:25-31`). Variants get only a bounds check (`WorkspaceState+VariantDefinitions.swift:134-151`). `ZoneGeometry.overlaps` has no caller outside tests (`ZoneGeometry.swift:100`). Split, heal and divider runs all assume a tiling. Ids: model-fit-8, templates-4. Duplicates merged: geometry-edges-5, owner-intent-9.
- **No invariant checks the editor's main risks.** None checks that a `.zone` placement names an existing zone, that ids are unique, or that the layout tiles (`Invariant.swift:1-37`). Checking only untouched ids would pass even if the split zone's windows were lost. Ids: reducer-6, tests-4.
- **Random sequences.** `RandomEvents` needs a branch per new event (`Tests/KokoCoreTests/Support/RandomEvents.swift:19-20`). There is no property test over sequences of edits. Id: tests-7; seats-7 merged.

### J. Accordion zones (major/minor)

- **Every edit must store the new layout first, then compute restores through `zoneFrame`.** The accordion pass skips windows the event already restored (`WorkspaceState+Accordion.swift:85-98`; `WorkspaceState+BuildMode.swift:76-83`). Id: accordion-3.
- **A full-screen editor would cover the only place marks are set.** That place is the panel's Accordion pickers, at screenSaver+1 (`BuildModePanelView.swift:75-96`; `BuildModePanelController.swift:58`). Id: accordion-6.
- **The Issue does not say whether the editor draws marks.** The overlay draws "N ↔"/"N ↕" (`ZoneOverlayModel.swift:52-58`). Id: accordion-7; owner-intent-7 merged.
- **A small zone flattens an accordion.** A 0.1 zone falls under accordionFrame's 120 pt `minimumSide`, so the stack step becomes 0 (`ZoneGeometry+Accordion.swift:9-16`). Id: accordion-8.
- **Ported Plonk tests are rect-only and cannot cover marks.** Id: accordion-9.

### K. Window effects and persistence (major/minor)

- **"Applies at once" is undefined for a drag.** Each event writes `state.json` (awaited) and mirrors the variants into settings.json (`Engine.swift:283,292-303`). The overlay warns that rebuilding on every move drops frames (`ZoneOverlay.swift:18-21`). C12 (one event per drag, on release) never reached the Issue (`spec.md:64`). Ids: ux-7, window-effects-2, platform-9; reducer-8 merged.
- **The snapshot's transience is unstated.** No test checks it stays out of the JSON (`RuntimeStateCodecTests.swift:159`; `EngineVariantsTests.swift:142`). Ids: staleness-9, tests-10.
- **Renumbered seats must survive a relaunch.** `adoptVariantDefinitions` re-ids or re-seats on any difference (`WorkspaceState+VariantDefinitions.swift:92-118`). Ids: seats-6; variants-7 (overstated).
- **Apps that refuse a zone size.** Splits create smaller zones. GitHub Desktop spilled 225 pt (`hand-test.md:19,28`). Issue 17's HUD would repeat on every edit and sits below the panel (`LiveHUD.swift:58`). Ids: window-effects-3, owner-intent-3; ux-12 (overstated: Issue 17 covers the report).
- **Parked, minimised and left-alone members change zone silently** (`WorkspaceState+Pointer.swift:171-173`). Id: window-effects-6.
- **Editor opacity is unstated.** Id: window-effects-1 (overstated: the overlay is tinted at alpha 0.10, `ZoneOverlay.swift:84-87`).

### L. Platform surface (major/minor)

- **Nothing in koko takes clicks or keys over a display.** The overlay is borderless, nonactivating and `ignoresMouseEvents` (`ZoneOverlay.swift:1-2,31-39`). Sources has no `mouseDown`, `canBecomeKey` or `acceptsFirstMouse`. Id: platform-2.
- **The listen-only mouse tap arms a drag on the window under the editor.** `windowUnderCursor` skips non-zero layers (`WindowUnderCursor.swift:3-15`), and `grab()` arms (`WorkspaceState+Pointer.swift:13-19,194-204`). This is a plausible race that was traced in code, not reproduced. Id: platform-3.
- **Window levels and Done naming.** The overlay and HUD sit at `.screenSaver`, the panel at +1 and alerts at +2. The panel's Done leaves build mode. Id: platform-6.
- **"Full-screen" must not mean native full screen.** The overlay lacks `.fullScreenAuxiliary` and the panel has it (`ZoneOverlay.swift:39`; `BuildModePanelController.swift:63`). Id: platform-7.
- **Right-click and ⇧-click need the editor's own NSView.** The tap is left-button only (`LiveMouseTap.swift:15-25`). Id: platform-8.
- **The canvas must use the core `visibleFrame`.** That frame has the bar inset cut off (`LiveDisplayProvider.swift:15-21`; `Display.swift:5-13`). It needs the `FocusBorderPanel` no-clamp override for the display above main (`FocusBorderPanel.swift:3-12`). Ids: displays-7; platform-4 (overstated: the overlay already does this).
- **One layout lands on 1470 pt and 1920 pt displays.** The editor should show sizes in points (`hand-test.md:19,28`). Id: displays-5.
- **A full-screen surface hides the windows it arranges and blocks build mode's window drags.** The shape is an owner UX choice, not a technical requirement (`classify-e1.md:13`; `future-candidates.md:173`). Id: ux-8.
- **No hints for hidden gestures.** Id: ux-10.
- **No hand-check companion Issue (SW-24, `docs/swift.md:69`).** Precedent: `.scratch/zone-resize/issues/03-divider-resize-on-this-mac.md`. Id: tests-12.

### M. Templates and reuse (major/minor)

- **The saving route points at a slice that never shipped.** The parent spec routes saving through the archived templates-with-apps slice (`spec.md:22,33`). The shipped Save as template and Overwrite already capture zones and marks (`Engine+Templates.swift:18-26,65-72`). Id: templates-1.
- **Reuse routes are unstated.** To use a layout in another workspace, save it as a template. To keep an alternative in this workspace, use New variant (`WorkspaceState+Variants.swift:121-132`). Id: templates-5.
- **Edits never update a template.** The panel's current mark needs exact equality (`BuildModePanelModel.swift:65`). Id: templates-6.
- **There is no way to delete your own templates** (`UserSettings+Templates.swift:22,36,49`). Id: templates-9.
- **The "too complex" rating rests on premises that no longer hold** (`future-candidates.md:54,107,144,173`). Id: templates-8.

### N. Stale text, owner intent and the domain language (minor/major)

- **"Moves into the pure zone geometry" and "moved out of the view" describe nothing real.** The divider math is already pure and tested (`ZoneGeometry+Divider.swift:28-40`; `ZoneDividerTests.swift:66-98`). Split and heal do not exist (`ZoneGeometry.swift:6-110`). `ZoneLayoutTests` names Plonk's `ZoneSetEditingTests` but holds no editing tests (`Tests/KokoCoreTests/ZoneLayoutTests.swift:1` vs `:37-152`). The typecheck checkbox is current (`.agent-relay-lite/config.json:7`). Ids: staleness-6, tests-11. Duplicates merged: model-fit-11, slicing-7, domain-docs-9.
- **No Plonk editor file is named.** No Plonk editor code is in the repo (`THIRD_PARTY_NOTICES.md:9-19`). ADR-0008 requires a named source (`docs/adr/0008-copy-mit-code-with-attribution.md:11,16-17`). zone-resize's notes say Plonk's editor moves one zone at a time, not a divider (`.scratch/zone-resize/spec.md:29`). Id: staleness-8.
- **The editor never shows seated apps.** Those apps were the main content of the owner's own editor (`.scratch/aeroespace-fork/work/ui.json:18-26,38,77-84`). Seats are shown nowhere in koko today (`docs/spec/build-mode-and-templates.md:204`). Id: owner-intent-1; ux-13 merged.
- **The Issue does not use the glossary terms Variant, Seat and Accordion zone** (`GLOSSARY.md:55,67,75,103`). Id: domain-docs-3.
- **Split, Heal, Magnet and Zone number have no glossary entries.** "Divider" is defined only through window resize (`GLOSSARY.md:87-89`). Id: domain-docs-5.
- **GLOSSARY "Zone layout editor" still says MVP 04.** "Build mode" lists an old panel (`GLOSSARY.md:174-178,185-187`). Id: domain-docs-6.
- **Several records say "no editor" or "MVP 04".** They are listed in section 7. Ids: domain-docs-7, staleness-10, templates-8.
- **Keyboard editing was the main surface of the owner's old editor** (`ui.json:38,42-62`). Id: owner-intent-5 (overstated: Esc in build mode is global and does not need a key window).

## 3. Not verified

- Whether AppKit delivers the first click to a nonactivating panel without `acceptsFirstMouse` (platform-2). Not run.
- The mouse-tap and restore race under an editor (platform-3). Traced in code, not reproduced.
- The replug case where build mode stays on while the build display's workspace changes (displays-4). Traced in code, not run.
- Whether a settings.json write can lag behind or be lost after the state.json write (seats-6, variants-7). Also whether `writeSettings` merges writes (window-effects-2).
- Whether any current path already leaves a `.zone` placement naming a missing zone, which a new invariant would then report (reducer-6).
- Whether Plonk's editor source fits koko's flat `ZoneRect` model. It is outside the repo (staleness-8).
- The claim that SwiftUI on macOS has no plain right-click gesture. From memory (platform-8).
- Whether any `ZoneResizeTests` case drops a window near another zone's edge (tests-6).
- The 2.2 s HUD duration. `LiveHUD.swift:12` shows only a 0.35 s fade (ux-10).
- Whether a running koko writes back a template deleted by hand in settings.json (templates-9).
- Whether the engine reads back a window's frame after a restore, for a post-restore size warning (ux-12).
- The "bar snapshot" cost of a transient field missing from `persistedPart` (reducer-3).
- Native full-screen Space and collectionBehavior behaviour of a new panel (platform-7). Not run.
- Whether `.scratch/aeroespace-fork/spec.md:10` ("The owner already uses koko daily") should be corrected. It conflicts with the 2026-11-23 input (templates-8).

## 4. Questions for the owner

"Blocks S1" means the first slice (section 5) cannot be finished without an answer. Each question has a recommended default that the draft in section 6 uses until you answer.

1. **Editor shape.** *Blocks S1.*
   - (a) A separate full-screen editor, as in the Issue. A clean canvas, but it covers or blocks the real windows and window drags, and adds a mode inside build mode with its own Esc and Done.
   - (b) An "Edit zones" mode in build mode that makes the build display's zones clickable. Windows stay visible, and there is one Done. It needs a new interactive panel and a rule for window drags while editing.
   - (c) Split and Delete buttons on the panel's zone rows first, then (b). The cheapest: no new mouse surface, fully reducer-testable. Splits land at the midpoint until the canvas exists.
   - Recommended: (c) then (b).
2. **Which half of a split keeps the zone's id, and with it its windows, seats and accordion mark?** *Blocks S1.*
   - (a) Always the top or left half. Deterministic and easy to test. The new zone starts empty.
   - (b) The half under the click. More direct, but only works with a canvas, and less predictable.
   - (c) Spread windows by where their centre falls. Keeps more in place, but needs per-window rules and seat splitting.
3. **Where does the new zone go in the zone order?** *Blocks S1.*
   - (a) Right after the zone it came from. Reading order stays local, but later zones' F1-F9 numbers and settings.json numbers shift by one. Building Quarters by hand then gives a different order from the template, so the panel will not mark it as Quarters.
   - (b) At the end. Existing numbers never move, but numbers no longer read left to right.
4. **Accordion mark on a split.** *Blocks S1.*
   - (a) The id-keeping half keeps the mark and the whole stack, and the new half starts unmarked. Cheapest, and matches the template rule.
   - (b) Both halves are marked. One more rule, and an empty marked half shows nothing.
5. **Smallest zone a split may make.** *Blocks S1.*
   - (a) The divider code's 0.1 per axis, so a split needs a side of at least 0.2. Consistent with resize, but about 86 pt tall on the MacBook.
   - (b) A points floor on the build display. Then a layout valid on one display can be under the minimum on another.
6. **Edit scope.** *Blocks S1 only if the answer is not (a).*
   - (a) The active variant, for the display configuration in use, as built. Costs nothing new.
   - (b) Every configuration of the active variant. Needs a remap per configuration with stable ids. replaceZones would re-mint them.
   - (c) A layout per display. Needs a model change, a state.json schema bump and an ADR that supersedes ADR-0010:27.
   - Editing a configuration that is not connected, or a variant that is not active, is out of scope unless you ask for it.
7. **Timing.** *Blocks S1 sequencing.*
   - (a) Start after daily-workflow-gaps 17, 18 and 19 (all ready-for-agent). This avoids conflicts in the seat, spec and random-test files, and settles 19's "taken zone" rule before splits add empty zones.
   - (b) Start now and accept rebases.
   - mvp-03 #17 does not need to come first.
8. **Plonk port or fresh code for split and heal?** *Not blocking; default is fresh code.*
   - (a) Fresh koko code, with Plonk as a reference only. zone-resize found Plonk's editor moves one zone at a time (`.scratch/zone-resize/spec.md:29`).
   - (b) A port. Needs the Plonk source files named, the ADR-0008 exclusions applied and THIRD_PARTY_NOTICES updated.
9. **Delete when no single neighbour covers the whole edge (Priority, T-junctions), plus the tie rule (Thirds middle, Quarters).** *Blocks S2.*
   - (a) Delete is disabled for that zone. Simple, and one nil row per case.
   - (b) Grow every zone on the one side whose zones exactly cover the edge. Covers more cases, but needs a rule for which grown zone takes the windows and seats (for example, the one that overlaps the deleted zone most).
   - (c) The longest shared edge wins and leaves a hole. This breaks the tiling. Not recommended.
   - For ties: the first in layout order, or left/top first.
   - Deleting the last zone is always disabled.
10. **What a deleted zone's seats and mark do.** *Blocks S2.*
    - Seats: (a) move to the zone that takes its windows, appended and without duplicates, as replaceZones does; (b) unseated, which silently loses your setup; or (c) delete refused until the zone is unseated.
    - Mark: (a) dropped, and the grown zone keeps its own; (b) taken over when the grown zone has none; or (c) refuse to delete an accordion zone that holds windows.
11. **Layouts that are not a tiling, and new invariants.** *Blocks S2.*
    - Non-tiling layouts (hand-edited settings.json): (a) delete is disabled on them; (b) the editor refuses to open; or (c) the layout is normalised first, which means new geometry.
    - Invariants: also add "every zone placement names a zone of its layout" and "zone ids are unique"? They may expose existing paths (not checked).
    - Template validation on load or save: yes or no?
12. **What the canvas shows.** *Blocks S3.*
    - Seats: (a) seated apps per zone, read-only; (b) plus an app picker to edit seats, which means new events and a picker; or (c) nothing.
    - Stacked edges: draw only the "N ↔/↕" label, or also the offset stack outlines?
    - Coverage: the visible frame only (the menu bar, Dock and your bar stay usable), or the whole display?
13. **Esc and Done while editing, and how deep undo goes.** *Blocks S6 only.*
    - (a) No revert. Esc and Done keep today's meaning, and "New variant…" is the safety net. Nothing to build.
    - (b) Esc reverts and stays in build mode. Needs a new event, a HotkeyService condition, a HotkeyBindingTests change, a transient snapshot of the whole Arrangement and a merge rule.
    - (c) Esc reverts and leaves build mode. The same cost as (b), with less control.
    - Optionally, ⌘Z steps back one edit (a snapshot list).
    - Recommended: (a) until you have used S1 to S4.
14. **If revert exists, what ends or limits the session?** *Blocks S6.*
    - Events that might end it: a variant change, a template choice, a display change, a workspace switch, build mode ending, a relaunch.
    - (a) The session ends and keeps the edits. One rule.
    - (b) Those actions are blocked while editing. Needs a hotkey condition and disabled panel controls.
    - Seat recording and snaps during the session: pause them, or let a whole-Arrangement revert discard them?
15. **Precision.** *Blocks S5.*
    - (a) Hold a modifier to bypass the magnet. ⇧ is taken by "free", and ⌥ competes with macOS tiling.
    - (b) A typed % field per divider.
    - (c) A live % and pt readout.
    - (d) Neighbour-edge snap and nested fractions (half of this column).
    - Should any new snap be an editor-only parameter (resize unchanged) or shared with window-edge resize (one behaviour, but it changes a shipped, hand-checked feature)?
    - Should a cross junction (Quarters) drag as one grid line?
16. **Size warnings.** *Blocks S7.*
    - (a) Zone sizes in points only.
    - (b) Mark zones that Issue 17 last reported. Needs Issue 17 first, and adds no state.
    - (c) Remember learned app minimums so the editor can warn ahead. Adds persisted state and a schema bump.
17. **Templates.** *Not blocking.*
    - Add Delete for your own templates as a small companion Issue?
    - May a template be chosen while the editor is open?
18. **Records.** *Not blocking.*
    - Record the 2026-11-23 input in the new spec's owner decisions, with pointers from `.scratch/aeroespace-fork/spec.md:12` and future-candidates D9?
    - Correct `.scratch/aeroespace-fork/spec.md:10`?

## 5. Proposed slices

One future Issue per slice, in `.scratch/zone-layout-editor/issues/`, in build order. Each UI slice gets a ready-for-human hand-check Issue (SW-24).

1. **S1: Split a zone from the build panel.** You can split any zone top and bottom, or left and right, at its midpoint from its panel row. The windows, seats and mark stay on the kept half, and you can save the result with Save as template. Depends on owner questions 1-7.
2. **S2: Delete a zone from the build panel.** You can remove a zone, and a neighbour (or the zones on one side) grows to fill it. Its windows and seats move as decided. The control is disabled where no clean heal exists and on the last zone. Adds the tiling check. Depends on S1 (the in-place writer and the editing tests) and questions 9-11.
3. **S3: An interactive canvas on the build display.** You see the zones with numbers, marks and (per question 12) seated apps, and you can drag any divider, including between empty zones. The divider is previewed locally and committed in one event on release through `movingDivider`. Starts by extracting the id-keeping write-and-restore tail out of the private `moveDividers`. Depends on S1, questions 1 and 12, and a hand-check Issue.
4. **S4: Split and delete on the canvas.** You can split by clicking, with a ghost line, and delete from the zone, with a preview of what grows and disabled feedback. Reuses the S1 and S2 events. Depends on S2, S3 and question 2's gesture form.
5. **S5: Precision (optional).** You can reach exact sizes such as 51.6% through a magnet bypass, a readout or a field, and (if wanted) snap to neighbouring edges or nested fractions, through a parameter so window resize keeps its behaviour. Depends on S3 and question 15.
6. **S6: Revert and undo (optional).** You can throw away a session's edits with Esc, or step back with ⌘Z. Depends on S3 and questions 13-14.
7. **S7: Size warnings (optional).** You see when a zone is too small for the app in it. Depends on daily-workflow-gaps 17 and question 16.
8. **Companion (optional, independent): Delete your own templates.** Depends on question 17.

## 6. Revised Issue 01 (draft)

Path: `.scratch/zone-layout-editor/issues/01-split-a-zone-from-the-build-panel.md`

```markdown
# 01: Split a zone from the build panel

**What to build:** the first slice of the zone layout editor the owner asked for on 2026-11-23 (see this folder's spec). In build mode, each zone row of the build panel gets two buttons: "Split top and bottom" and "Split left and right". A click splits that zone at its midpoint into two zones, in the layout of the active variant of the workspace shown on the build display, for the display configuration in use. The edit is live like a template choice: it applies at once and is saved like any other change (UX-1). There is no Save step and no revert. Esc and Done keep today's meaning (they leave build mode and keep every change). To try a split safely, make a "New variant…" first. The result can be kept with the existing "Save as template…". A canvas, delete and divider drags without a window come in later Issues.

**Files:** Sources/KokoCore/Zones/ZoneGeometry+Split.swift (new), Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+ZoneEditing.swift (new), Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Sources/KokoSpaces/BuildModePanelView.swift, Tests/KokoCoreTests/ZoneSplitGeometryTests.swift (new), Tests/KokoCoreTests/ZoneSplitRuleTests.swift (new), Tests/KokoCoreTests/BuildModePanelModelTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineVariantsTests.swift, docs/spec/build-mode-and-templates.md, GLOSSARY.md

**Blocked by:** none

**Status:** needs-triage

**Notes:**

- Line numbers are from main at d40d8da.
- Owner answers needed before this is ready-for-agent. Each has a recommended default, which the criteria below assume. If the owner chooses otherwise, change the criteria.
  1. Which half keeps the zone's id, and with it its windows, seats and accordion mark? Default: the top half (top and bottom) or the left half (left and right).
  2. Where does the new zone go in the zone order? Default: right after the zone it came from. Cost: every later zone's number shifts by one, both for ⌃⌥⌘F1-F9 and in settings.json.
  3. Does the new half of an accordion zone get the mark? Default: no, it starts unmarked.
  4. Smallest split: default a split is refused when the zone's side on the split axis is under 2 × `ZoneGeometry.minimumZoneFraction` (0.1), so neither half is under the divider code's minimum.
  5. Start now, or after daily-workflow-gaps 17, 18 and 19? 18 and 19 touch WorkspaceState+Seats.swift, the same random-test files and docs/spec/build-mode-and-templates.md, and 19 settles which zones count as taken.
  6. Scope stays the as-built one (active variant, current display configuration). Other variants and configurations keep their layouts.

What happens today:
- Only two things change a zone layout. A template choice goes through `Arrangement.replaceZones` (`Sources/KokoCore/Workspace/Arrangement.swift:28-59`). It gives every zone a new id (`ZoneLayout(rects:accordions:ids:)`, `Sources/KokoCore/Zones/ZoneLayout.swift:19-22`) and remaps placements and seats by overlap. Resizing a zoned window by a shared edge goes through the private `moveDividers` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:129-177`). It keeps ids by index (`:159`), then restores every shown, not-left-alone member of a changed zone in window-key order (`:162-177`).
- The panel already has one row per zone with an event gated to the build display: `setAccordion` (`Sources/KokoSpaces/BuildModePanelView.swift:72-96`, `Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift:122-130`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:6-17, :50`).
- A zone's number is its index + 1. ⌃⌥⌘F-n uses it (`Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:4-5, :15`), the overlay draws it (`Sources/KokoCore/Drag/ZoneOverlayModel.swift:52`), and settings.json stores seats and marks by it (`Sources/KokoCore/Settings/VariantSeat.swift:13-18`, `Sources/KokoCore/Zones/TemplateAccordion.swift:1-3`).
- Seats are keyed by zone id in the arrangement (`Arrangement.swift:12`). Invariant 12 requires each seat key to be a zone of the layout (`Sources/KokoCore/Workspace/Invariant.swift:37`).
- The layout written is the active variant's for `currentConfiguration` (`Sources/KokoCore/Workspace/Workspace.swift:30-36`). It follows the workspace to any display of that configuration.
- A divider whose zones are already under 0.1 does not move (`Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:84-88`, `Tests/KokoCoreTests/ZoneDividerTests.swift:92-98`). That is why split has a minimum.
- Esc while building is `.setBuildMode(false)` (`Sources/KokoCore/Hotkeys/HotkeyBinding.swift:14`), and so is the panel's Done (`BuildModePanelView.swift:63`). This Issue does not change either.

The change:
- Pure geometry in `ZoneGeometry+Split.swift`: `ZoneGeometry.splitting(_ zones: [ZoneRect], at index: Int, _ direction: SplitDirection) -> [ZoneRect]?`, with `SplitDirection` being `.topAndBottom` or `.leftAndRight`.
  - The line is computed once, at the midpoint.
  - The first half is `near..line`, at `index`. The second half is `line..far`, with its size taken as `far - line`, inserted at `index + 1` (owner answer 2). Untouched rects are returned byte for byte.
  - Nil when `index` is out of range, or when the side on that axis is under `2 * minimumZoneFraction`. Make `minimumZoneFraction` package-visible if needed. Do not add a second constant.
  - Fresh code. Plonk's editor moves one zone at a time (`.scratch/zone-resize/spec.md:29`). If anything is copied, follow ADR-0008 and SW-44.
- A new event `.splitZone(ZoneID, SplitDirection, on: DisplayID)` in `Event.swift`, next to `setAccordion` (`:50`), dispatched in `WorkspaceState+Handle.swift` (next to `:99-100`), to the rule `splitZone` in the new `WorkspaceState+ZoneEditing.swift`.
  - Guards, as `setAccordion` does: `desk.view == .building`, `display == desk.buildDisplay`, and the zone is in the layout of the workspace shown there, for `currentConfiguration`. Anything else, including a refused split, returns `[]` and changes nothing.
  - Edit in place. The old `Zone` keeps its id and accordion with the first half's rect. The new `Zone(id: nextIDs.mintZoneID(), rect: secondHalf, accordion: nil)` goes in the new array. Write it with `ZoneLayout(zones:)`.
  - Never call `replaceZones`, `chooseTemplate` or `ZoneLayout(rects:accordions:ids:)`: they re-mint every id and re-apply marks by number.
  - Placements and seats do not change. They stay on the kept id, so the new zone starts empty and unseated.
  - Effects: after the new layout is stored, restore each shown, not-left-alone member placed in the split zone to its `zoneFrame` on the build display, in window-key order. Store first, so accordion counts come from the new layout (`Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:76-83`). The accordion pass (`WorkspaceState+Accordion.swift:85-98`) skips windows the rule already restored.
  - Do not copy the restore loop a third time. Move the tail of `moveDividers` (`WorkspaceState+Pointer.swift:158-177`) into one internal helper that takes the new zones and the changed ids, and call it from both. `ZoneResizeTests` stay green as the guard.
- Panel: `BuildModePanelModel.ZoneRow` gains `canSplitTopAndBottom` and `canSplitLeftAndRight`, true when `splitting` returns non-nil. The view adds the two buttons to each row of the Accordion section (`BuildModePanelView.swift:72-96`), disabled with the help text "Too small to split" when false. Whether the section is renamed "Zones" is a design call for the review.
- One event per click. The Engine already persists state.json and mirrors the variants into settings.json after each event (`Sources/KokoPlatform/Engine/Engine.swift:283, :292`). No Engine change.
- Out of scope: delete, a canvas, divider drags without a window, Esc revert, neighbour-edge snap, editing another variant or a configuration that is not connected.

**Rules:** SW-13, SW-14, SW-20, SW-23, SW-24, SW-29, SW-42, SW-43, SW-47.

- [ ] Test first (SW-20): `ZoneSplitGeometryTests`, table over the built-ins (`Sources/KokoCore/Zones/BuiltInTemplates.swift:9-26`):
  - Full top and bottom gives (0,0,1,0.5), (0,0.5,1,0.5).
  - Full left and right gives exactly Halves' rects.
  - Halves zone 1 left and right gives (0.5,0,0.25,1) at index 1 and (0.75,0,0.25,1) at index 2, and zone 0 is unchanged.
  - Priority's top-right zone top and bottom.
  - A zone 0.19 wide is refused for left and right, and one 0.2 wide is accepted.
  - An index out of range gives nil.
  - For every row: the area sums to the input's, every rect is in bounds, `ZoneGeometry.overlaps` is empty, and untouched rects are equal byte for byte.
- [ ] Test first: a split followed by `ZoneGeometry.movingDivider` on the new line moves both halves, so the shared edge is found as one run.
- [ ] Test first: `ZoneSplitRuleTests."in build mode, splitting zone 1 of Halves top and bottom keeps its id, windows and seat on the top half and adds one empty zone after it"`.
  - Setup: two windows snapped into zone 1, so the app is seated there.
  - Layout: three zones; zone 1 keeps its id with the top half.
  - New zone: one new id (`nextIDs` advances by one), at index 1, unmarked.
  - Placements and seats are unchanged.
  - Effects are exactly the two `.restore`s to the top half's frame, in window-key order.
  - `expectInvariantsHold` after the step.
  - Every `.zone` placement still names a zone of the layout.
- [ ] Test first: `ZoneSplitRuleTests."a split outside build mode, on a display that is not the build display, of a zone not in the layout, or of a zone too small changes nothing"` (one argument per case): `[]` and an unchanged state.
- [ ] Test first: scope. After a split, the workspace's other variant keeps its layout when chosen again. Another workspace with the same template keeps its layout. On `TwoDisplayDesk`, the arrangement of the other display configuration is unchanged.
- [ ] Test first: accordion. Splitting a vertical accordion zone holding two windows top and bottom keeps the mark and both windows on the kept half, restored at `accordionFrame` with count 2 in its frame. The new zone is unmarked.
- [ ] Test first: numbers. After splitting zone 1 of Thirds, the old zone 2 is zone 3: ⌃⌥⌘F3 puts the front window in it. `variantDefinitions` writes its seat under number 3. `adoptVariantDefinitions(variantDefinitions, savedIn: currentConfiguration)` then changes nothing (no zone id re-minted).
- [ ] Test first: `BuildModePanelModelTests`. The rows carry the two split flags (false for a zone under 0.2 on that axis). After splitting Full left and right, the panel marks Halves as the current template.
- [ ] Test first: `RandomEvents` gets a `splitZone` branch on its own stream (`Tests/KokoCoreTests/Support/RandomEvents.swift:19-20`). `RandomSequenceTests` counts splits, the count is > 0 for every seed, and the invariants hold after every step.
- [ ] Test first: `EngineVariantsTests`. A split writes the variants to settings.json once, like the divider move row (`Tests/KokoPlatformTests/EngineVariantsTests.swift:142`).
- [ ] Guard (passes before and after): `ZoneResizeTests` and `BuildModeTests` unchanged, and `HotkeyBindingTests` still pins Esc to `.setBuildMode(false)` (`Tests/KokoCoreTests/HotkeyBindingTests.swift:61-62`).
- [ ] Docs, as built:
  - `docs/spec/build-mode-and-templates.md`: the panel section gets split, and line 201's "Not covered" keeps only delete and drawing.
  - GLOSSARY: new "Split" and "Zone number" entries; "Build-mode panel" lists the split buttons; "Zone layout editor" points at this folder instead of "MVP 04".
- [ ] Manual check after install (SW-24), on the owner's Mac, MacBook main with the AW2724HF above. Back up settings.json first and restore it byte for byte at the end. Record the results in Comments.
  - Split a zone holding a window both ways on each display. The window shrinks into the kept half, and the overlay shows the new numbers at once.
  - A tiny zone's buttons are disabled.
  - Save as template stores the split layout.
  - Esc and Done still leave build mode with the split kept.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-23: written from the review of the archived `.scratch/archive/mvp-04-edit-and-share/issues/01-zone-layout-editor.md`, which stays as reference. Later slices: 02 delete from the panel, 03 canvas with divider drag, 04 split and delete on the canvas, then optional precision, revert and size warnings (this folder's spec).
```

## 7. Docs that would change

- `.scratch/aeroespace-fork/spec.md:12`: replace "No visual editor is planned…" with the owner's 2026-11-23 answer (an editor is wanted) and a link to `.scratch/zone-layout-editor/spec.md`. Qualify `:9`: one preset because koko is not yet in real use, so it is not evidence of feature need. Check `:10` ("already uses koko daily") with the owner.
- `.scratch/zone-layout-editor/spec.md` (new): a Status line, the owner's 2026-11-23 input as the first owner decision, the slice list and the owner questions.
- `.scratch/archive/mvp-04-edit-and-share/issues/01-zone-layout-editor.md`: one Comments line pointing to the new folder. Leave its Status alone.
- `docs/decisions/future-candidates.md:54,107,144,173,185`: record D9's editor answer, and mark those rows as superseded by the owner's 2026-11-23 input.
- `GLOSSARY.md:185-187`:
  - "Zone layout editor" drops "(MVP 04)" and matches the chosen shape.
  - `:87-89` "Divider" adds "or by dragging it in the zone layout editor" (with S3).
  - New entries: Split, Zone number, and later Heal and Magnet.
  - `:174-178`: Build mode and Build-mode panel list the current panel.
- `docs/spec/build-mode-and-templates.md:201`: "Not covered" shrinks with each slice as it ships. The panel section gains split, then delete.
- `docs/spec/README.md:56`: the "No hand-drawn zones" summary is updated as slices ship.
- `docs/adr/0008-copy-mit-code-with-attribution.md:15`: a one-line amendment saying the editing tests come with `.scratch/zone-layout-editor/`, not "the MVP 04 editor".
- `.scratch/zone-resize/spec.md:29`: point at `.scratch/zone-layout-editor/` instead of mvp-04-edit-and-share Issue 01.
- `.scratch/daily-workflow-gaps/ledger.md`: add rows 17-19 before any editor Issue cites them as blockers.
- `docs/decisions/open-questions.md:30-32` (OQ-13): changes only if the owner later picks an Esc revert (question 13).
- `THIRD_PARTY_NOTICES.md`: changes only if Plonk code is copied (question 8).

Not checked: I did not build or run anything. The Plonk source is outside the repo and was not read. The race (platform-3) and the replug case (displays-4) were traced in code only. The draft Issue's new type names (`SplitDirection`, the test file names) are suggestions, not checked against the review's preferences.