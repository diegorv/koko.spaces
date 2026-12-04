# Logging audit: core-displays-zones-drag

Slice: `Sources/KokoCore/Displays/`, `Sources/KokoCore/Zones/`, `Sources/KokoCore/Drag/` (32 files). KokoCore is a pure reducer (ADR-0002): none of these files imports `os`, none logs. Every gap below therefore needs a way to carry the decision out of the core.

Facts re-checked in the repo and relied on:
- `Engine.process` (Engine.swift ~403-433) writes one `events` line per event. For a `.pointer` event it is `#<n> pointer queued <q> effects <k>` and `EventLogLine.level` makes every `.pointer` event `.debug` unless `desk.shown` changed. A drag's drop never changes `desk.shown` (a `cross` moves a member, not a shown workspace). So a drop is never in the unified-log store and never in a day file. Today nothing says what a drop did.
- The Engine already has an inout side channel out of the core: `WorkspaceState.handle(_:acceptedFreePlacement:)` returns the window whose free placement the pointer rule accepted. A second inout value (or a richer one) is the cheapest way to get a reason out without breaking purity. The core also already returns a log-like string once: `putBack` returns `"<app> moved back to <display>"` and `chooseProfile` returns `"Profile: ..."` as an `.announce` HUD effect.
- `windowUnderCursor`, `windowsNearCursor` are called only from `Sources/KokoPlatform/Pointer/PointerService.swift:178,181`. `FocusBorderModel(state)` and `ZoneOverlayModel(state)` are built only inside `Observations {}` closures in `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:62` and `ZoneOverlay.swift:48`; neither file has a Logger.
- Settings decode goes through `SettingsCodec.decodeReportingHotkeys` (Sources/KokoCore/Settings/SettingsCodec.swift:37). `LiveSettingsFile.load` (Sources/KokoPlatform/Settings/LiveSettingsFile.swift:59-82) logs only `hotkeysError` and `variantsError`. Nothing reports a dropped profile, rule, preference, accordion mark or colour. State decode: `Engine.readRuntimeState` logs `type code` publicly and the error text privately, then sets the whole `state.json` aside.
- `WorkspaceState.init(from:)` (WorkspaceState.swift:244) decodes `savedArrangements` with a plain `try decodeIfPresent`, so one bad saved arrangement fails the whole state file.
- `ZoneGeometry.nearest`, `.neighbour`, `.covered`, `.overlaps` and `.union` have no caller in `Sources/` (grep). They are dead code from Plonk (only tests may use them), so they need no log.

## 1. Files read

All read in full.

| File | Lines |
|---|---|
| Sources/KokoCore/Displays/BarTopInset.swift | 14 |
| Sources/KokoCore/Displays/Display.swift | 46 |
| Sources/KokoCore/Displays/DisplayConfigurationID.swift | 33 |
| Sources/KokoCore/Displays/DisplayDirection.swift | 5 |
| Sources/KokoCore/Displays/DisplayID.swift | 45 |
| Sources/KokoCore/Displays/DisplayNames.swift | 62 |
| Sources/KokoCore/Displays/DisplayProfile.swift | 72 |
| Sources/KokoCore/Displays/FocusBorderSettings.swift | 69 |
| Sources/KokoCore/Displays/SavedArrangement.swift | 98 |
| Sources/KokoCore/Displays/SavedWorkspace.swift | 19 |
| Sources/KokoCore/Displays/SlotRule.swift | 103 |
| Sources/KokoCore/Zones/AccordionDirection.swift | 7 |
| Sources/KokoCore/Zones/AccordionPadding.swift | 11 |
| Sources/KokoCore/Zones/BuiltInTemplates.swift | 27 |
| Sources/KokoCore/Zones/Clamped.swift | 8 |
| Sources/KokoCore/Zones/FractionRect.swift | 14 |
| Sources/KokoCore/Zones/Template.swift | 39 |
| Sources/KokoCore/Zones/TemplateAccordion.swift | 52 |
| Sources/KokoCore/Zones/Zone.swift | 15 |
| Sources/KokoCore/Zones/ZoneGeometry+Accordion.swift | 26 |
| Sources/KokoCore/Zones/ZoneGeometry+Cursor.swift | 12 |
| Sources/KokoCore/Zones/ZoneGeometry+Divider.swift | 105 |
| Sources/KokoCore/Zones/ZoneGeometry+Fraction.swift | 16 |
| Sources/KokoCore/Zones/ZoneGeometry.swift | 111 |
| Sources/KokoCore/Zones/ZoneID.swift | 29 |
| Sources/KokoCore/Zones/ZoneLayout.swift | 40 |
| Sources/KokoCore/Zones/ZoneRect.swift | 25 |
| Sources/KokoCore/Drag/DragTuning.swift | 32 |
| Sources/KokoCore/Drag/FocusBorderModel.swift | 32 |
| Sources/KokoCore/Drag/WindowUnderCursor.swift | 31 |
| Sources/KokoCore/Drag/WorkspaceState+Pointer.swift | 285 |
| Sources/KokoCore/Drag/ZoneOverlayModel.swift | 65 |
| Total | 1548 |

Also read for context (not slice): `EventLogLine.swift` (level, processed, kind), `Engine.swift` process(), `WorkspaceState+Handle.swift` (pointer and displayProfilesChanged cases), `WorkspaceState+ProfileChoice.swift`, `WorkspaceState+Zone.swift` (snap), `WorkspaceState+Membership.swift` (cross), `DragState.swift`, `UserSettings+Codable.swift`, `UserSettings.swift` (first-launch init), `LiveSettingsFile.swift`, `Engine+RuntimeState.swift`, `PointerService.swift`, `FocusBorder.swift`.

## 2. Existing logs

No log call exists in the 32 files. That is correct for a pure core. Rows below are the adjacent logs that stand in for the slice today (all outside the slice).

| file:line | category | level | public / private | reaches the day file? | problem |
|---|---|---|---|---|---|
| (none in slice) | - | - | - | - | - |
| Sources/KokoPlatform/Engine/EventLogLine.swift:177 and :59 (the `pointer` kind and its level), written at Engine.swift ~422 | events | `.debug` (`.default` only if `desk.shown` changed, which a drag never does) | public: `#<n> pointer queued <q> effects <k>` | no (`.debug` is below `.notice`) | Vague: it says a pointer event was handled, not whether it was a down, drag, shift or up, and not what a drop decided. A snap, a cross, a divider move and a refused drop all read `effects 0..N`. Never persisted even for the drop, which is the one pointer event that changes state. |
| Sources/KokoPlatform/Pointer/PointerService.swift:99 | pointer | `.error` | public: "The mouse tap did not start; drags show no zones" | no (category `pointer` is not routed to EventLog) | Fixed text with no error code or reason; the only line in the pointer area. Not persisted past about 16 hours. |
| Sources/KokoPlatform/Settings/LiveSettingsFile.swift:63, :68, :82 | settings | `.error` | public: hotkeys and variants errors | no | Covers hotkeys and variants only. A dropped profile, rule, preference, accordion mark, bad focus colour or width is never reported (gaps 10, 11, 12). |
| Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:21 and :138-144 | runtime-state | `.error` | public: error type, NSError code; private: the error text (holds the coding path with profile names) | no | The coding path of a decode failure (for example `savedArrangements.<profile>.<combination>.savedAt`) is private, and the NSError code of a `DecodingError` is not informative, so the public line cannot tell which key killed the whole state (gap 14). |
| Sources/KokoPlatform/Engine/Engine+Termination.swift:30-34 | termination | notice | public: combination and profile of a quit-time save | no | Only covers a save at quit; no line for a rename that re-keys or overwrites a saved arrangement (gap 13). |

Indirect coverage by the Engine's per-event line for the events that reach this slice: `observed ... displays changed shown [..] -> [..] effects N` says a display change happened, not which profile was chosen, which slots the displays got or which rule matched. `displayProfilesChanged` appears as a kind with no payload (the renamed slots, dropped arrangements and chosen profile are invisible).

## 3. Gaps

Volume key: per click = once per mouse-down (hundreds a day); per drag = once per drag gesture (tens a day); per drop = once per mouse-up after a drag; rare = display, settings or lifecycle events (a few a day); per frame = never log above `.debug`.

Privacy convention used below (SW-28): public = window key raw value, workspace number, display key `<uuid>#<n>`, zone id raw value, member id, rule index, counts, edge names, enum reasons, millimetre-free numbers such as deltas and fractions. Private = frames, cursor points, display names, user-typed names (slot names, profile names, `nameContains`, template names, combination strings that embed slot names), bundle ids, window titles, HUD text.

Mechanism used by most Pointer entries ("DropTrace"): add a second inout value next to `acceptedFreePlacement` on `WorkspaceState.handle` / `track` / `drop` (for example `trace: inout [DragDecision]`), appended by the branches named below. The Engine writes it right after `state.handle` (Engine.swift ~419-428) with `eventLog.log(level:, line)` in category `events`, so the e2e oracle still parses the existing `#<n> pointer ...` line untouched and the new line is a separate `events` line. Alternative with no core change: the Engine diffs `before.drag` / `state.drag`, `before.workspaces` / `state.workspaces` (placement, zone layout) and the effect list for the same facts, but it cannot recover refusal reasons that leave the state unchanged, so refusal gaps need the trace.

### P1

**core-displays-zones-drag-01** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:81-133` | `drop(acceptedFreePlacement:)`
- Silent today: a drop picks one of eight outcomes and nothing says which: nothing (`:83` idle or armed, a click that never moved), refused by the guard (`:86-91`, see 02), snap to the highlighted zone with or without a `cross` (`:95-105`), cross to the display under the cursor with a free placement (`:106-112`), cross-to-other-display refused because the frame centre is not on the destination (`:107`, returns `[]`, window stays where macOS left it), divider move (`:113-117`), cross to the display that holds the frame centre (`:118-124`), centre on no display (`:119`, returns `[]`), or free placement on the window's own display (`:125-132`). Two of them (`:107`, `:119`) change nothing and leave the physical window wherever the user let go.
- Undiagnosable bug today: "I dragged Terminal onto the second monitor and it did not snap, then jumped back after a few seconds". Whether the cursor was on the target display, whether a zone was highlighted, whether ⇧ was down, whether the frame centre was on the cursor's display, and which branch ran are all unknowable after the fact. The next observation's `putBack` is also silent about why it fires.
- Proposed line (Engine, from the trace; data: `Grab` fields, `drag` kind, `underCursor`, highlighted zone, branch taken, effect list): category `events`, level `.notice` (`.debug` for the click-without-move outcome):
  - `#<index> pointer drop window <wk> <move|resize> shift <yes|no> highlight <zone id|none> cursor-display <dk|none> own-display <dk> -> <outcome>` where `<outcome>` is one of:
    - `snapped zone <zid> display <dk> crossed <yes|no> seated <yes|no>`
    - `crossed free display <dk> bar-clamped <yes|no>` (cursor-display branch `:106-112`)
    - `crossed free display <dk> bar-clamped <yes|no> by centre` (`:118-124`)
    - `stayed: cursor on <dk>, frame centre not there` (`:107`)
    - `stayed: frame centre on no display` (`:119`)
    - `dividers moved edges <left,right,top,bottom subset> restores <n>` (see 04, 05)
    - `free placement display <dk> workspace <n> bar-clamped <yes|no> recorded <yes|no>` (see 03)
    - `refused: <reason>` (see 02)
    - `click, no move` (`.debug`)
  - Private part: `start <frame> end <frame> placed <frame> cursor <point>`.
- Reaches the day file: yes (`events`, `.notice`), except the click outcome. Volume: per drop.
- Priority: P1.

**core-displays-zones-drag-02** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:86-91` | `drop` guard-else
- Silent today: one guard with seven conditions returns `[]` and the `defer` in `track` (`:40`) clears the drag. The conditions: show all is on (`desk.view == .showingAll`), the grabbed window is gone from `windows` (closed mid-drag), the window is no longer `.shown` (a workspace switch or a park landed while the button was down), its own display is gone (unplugged mid-drag), it is no longer a member of any workspace, its workspace is now hidden, the member lookup failed. No effect, no state change, no line.
- Undiagnosable bug today: "dragged a window, released, nothing recorded; the window sat in a place koko later put back". Was the display change the reason, a workspace switch, or the window being closed?
- Proposed line (Engine, from the trace): category `events`, level `.notice`, public text covered by 01: `... -> refused: <showing-all|window-gone|not-shown|display-gone|no-owner|workspace-hidden|no-member>`. Each condition appends its own reason, so split the `guard` into sequential `guard`s (or compute the reason before the guard).
- Reaches the day file: yes. Volume: rare (only when a drag races a state change).
- Priority: P1.

**core-displays-zones-drag-03** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:125-132` | `drop`, free-placement tail
- Silent today: `workspaces[workspace].arrangements[configuration]?.placements[member] = .free(...)` (`:126`) is an optional chain. When the workspace has no arrangement for the current display configuration, the assignment does nothing, but the next lines still set `visibility = .shown(frame: placed)` (`:130`), set `acceptedFreePlacement` (`:131`) and return a restore. The window's shown frame and its placement then disagree; the workspace will treat the window as having no placement for this configuration. `reseat` (`:127-129`) runs on an app whose placement was not recorded.
- Undiagnosable bug today: "after plugging in the second monitor I dragged a window to a new spot and a later display change moved it somewhere else". The placement was never recorded because the configuration had no arrangement; nothing says so.
- Proposed line (Engine, from the trace; the core appends `recorded no` when `arrangements[configuration]` is nil): category `events`, level `.error` (an invariant-adjacent fault, not a normal outcome), public: `#<index> pointer drop window <wk> free placement NOT recorded: workspace <n> has no arrangement for configuration <config id>`. `<config id>` is `DisplayConfigurationID.rawValue` (sorted display keys, public).
- Reaches the day file: yes. Volume: rare.
- Priority: P1.

**core-displays-zones-drag-04** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:113-117, 152-157, 170-175` | `moveDividers` returning nil
- Silent today: a resize without ⇧ of a window placed in a zone tries the divider rule first; every `nil` falls through to a free placement (`:125-132`), which turns a zone member into a free window. Reasons for nil: the workspace has no arrangement for the configuration (`:152`), the member's placement is not a zone (`:153`, for instance a free window resized: expected, not a fault), the arrangement has no layout (`:154`), the zone id is not in the layout (`:155`, a stale id), the dropped frame has no fraction because the display's visible frame has no size (`:156`, `ZoneGeometry.fraction` nil at ZoneGeometry+Fraction.swift:9), no edge moved beyond `sizeTolerance` (`:162-165`), or every moved edge lies on the border of the visible frame so `movingDivider` returned nil for each (ZoneGeometry+Divider.swift:55) and `movedAny` stays false (`:175`).
- Undiagnosable bug today: "I resized a zoned window by its right edge and it stopped being in the zone". The drop becomes a free placement and nothing says that the divider rule refused, nor whether the edge was on the screen border (expected), the layout was missing (bug) or the zone id was stale (bug).
- Proposed line (Engine, from the trace): category `events`, level `.notice`, public: `#<index> pointer drop window <wk> resize: divider rule skipped (<no-arrangement|not-zone-placement|no-layout|stale-zone <zid>|no-visible-size|no-edge-moved|edges-on-border: <edges>>) -> free placement`. Appended by `moveDividers` through the trace; folded into the outcome text of 01 (the free-placement branch carries the reason).
- Reaches the day file: yes. Volume: per resize drop.
- Priority: P1.

**core-displays-zones-drag-05** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:169-196` and `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:43-55, 84-89` | `moveDividers` result, `movingDivider`
- Silent today: when the divider rule runs, the requested position (`dropped.x`, ...) is changed by three silent steps: the magnet snaps it to a quarter, third, half (ZoneGeometry+Divider.swift:89, tolerance 0.02), the minimum zone fraction clamps it (`lowest`/`highest`, 0.1 per zone), and when the stored layout is already under the minimum `guard lowest <= highest else { return zones }` (:88) returns the zones unchanged, which the caller counts as a successful move (`movedAny = true`, `:173`). In that last case the layout is rewritten identically and the dropped window is restored to its old zone frame (the user's resize is reverted with no trace). Also `:183-185` and `:191-193` skip, without a trace, any member whose window is left alone, parked, or has no member entry: the layout changed but that window is not restored, so its frame no longer matches its zone.
- Undiagnosable bug today: "I dragged the divider to 40% and it ended at 33%" (magnet) or "the divider would not move" (clamp or unchanged). Or "a neighbouring window did not follow the divider" (skipped because left alone or parked).
- Proposed line (Engine, from the trace; the caller computes, per moved edge, the requested position from `dropped` and the applied position from `moved[index]`): category `events`, level `.notice`, public: `#<index> pointer divider <left|right|top|bottom> zone <zid> requested <0.000> applied <0.000> <snapped|clamped|unchanged|on-border>` per edge, then `#<index> pointer divider layout workspace <n> zones changed [<zid>,...] restores <n> skipped [<wk>:<left-alone|parked|no-member>,...]`.
- Reaches the day file: yes. Volume: per resize drop that touches a zone.
- Priority: P1.

**core-displays-zones-drag-06** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-20, 213-223` | `track(.down)`, `grab(at:over:)`
- Silent today: a mouse-down arms nothing, silently, when: show all is on (`:214`), no tracked window has that pid and window id (`:215-217`, a window koko never saw, or a stale CG window id), the window is left alone (`:218`), it is not `.shown` (parked or restoring), it has no owner workspace (`:219`), or its workspace is hidden. Then `drag = .idle` and every `.dragged` event is ignored. Also `:14` finds no display under the cursor, so `focusedDisplay` and `desktopClickDisplay` are left unchanged; a click on a gap between displays changes nothing.
- Undiagnosable bug today: "this window does not get zones when I drag it" (left alone? untracked? parked?). A click on one display that did not change the focused display.
- Proposed line: Engine, from the trace, category `pointer` in the unified log at `.debug` for every mouse-down: `down window <wk|none> display <dk|none> -> <armed|idle: showing-all|untracked|left-alone|not-shown|no-owner|workspace-hidden|desktop>`. Because mouse-downs are hundreds a day, persist only the interesting case: keep the last refusal reason in the Engine (a `lastGrabRefusal` set at `.down`, cleared at `.up`) and, on the first `.dragged` event of that gesture while `state.drag == .idle`, write one `events` line at `.notice`: `#<index> pointer drag ignored: <reason> window <wk|none> display <dk|none>`. Private: `cursor <point>`, window bounds (`entry.bounds`).
- Reaches the day file: only the "drag ignored" line (yes); the per-click line no. Volume: per click at `.debug`; "drag ignored" per drag that started on a refused window.
- Priority: P1.

**core-displays-zones-drag-07** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:228-255` | `follow(to:frame:)`
- Silent today: an armed drag becomes a resize when width or height changes by more than `sizeTolerance` (2 pt), else a move when the origin moved at least `moveThreshold` (4 pt) on either axis, else stays armed (`:237-243`). The resize test comes first. A move that also changes size by a few points (an app with a minimum size or a cell grid, such as a terminal) is classified as a resize, so no zone overlay shows and no snap happens. Nothing records the classification.
- Undiagnosable bug today: "zones do not show when I drag my terminal" (classified as a resize by 3 pt of width quantisation).
- Proposed line (Engine, from `before.drag` vs `state.drag`, when the kind changes only; data: `Grab.startFrame` vs `Grab.frame`): category `events`, level `.notice`: `#<index> pointer drag <armed|moving|resizing> -> <moving|resizing> window <wk> dx <n> dy <n> dw <n> dh <n>` (deltas in points, rounded to one decimal; frames themselves private). A drag that never leaves armed is the click case in 01.
- Reaches the day file: yes (it is the root decision for the whole drag). Volume: per drag (once, on the transition; not per mouse move).
- Priority: P1.

**core-displays-zones-drag-08** | `Sources/KokoCore/Displays/DisplayProfile.swift:63-71` and `Sources/KokoCore/Workspace/WorkspaceState+ProfileChoice.swift:22-26` | `DisplayProfile.chosen(by:among:)`, `chooseProfile(among:)`
- Silent today: `chosen` returns nil in two different cases, no profile classifies any non-built-in connected display, and two or more profiles do (`matches.count == 1`). Doc: "nil when no profile does or more than one does, which keeps the last active profile". `chooseProfile(among:)` also returns nil when the chosen profile is already active. Three outcomes (none, ambiguous, unchanged) are indistinguishable. A real change reaches only a HUD `.announce` (private text, not in any log).
- Undiagnosable bug today: "after I plugged in the office monitor koko kept the home profile, so my saved arrangement for that combination was never applied". Was it ambiguous (two profiles with rules matching the same display) or unmatched (the macOS name arrived later, or the rule's `nameContains` did not match)?
- Proposed line (Engine; data: `state.activeProfile` before and after, plus `DisplayProfile.chosen` re-evaluated by the Engine, or better, change `chosen` to return a `ProfileChoice` enum `{chosen(name, display), none, ambiguous(names)}` so the core gives the reason): category `events`, level `.notice`, public: `#<index> profile <kept|changed> matches <n> candidates <i,j,...>` where candidates are profile indices in settings order, plus when changed `active <index|none> -> <index>`. Private: `names <profile names> display <name>`.
- Reaches the day file: yes. Volume: rare (display changes).
- Priority: P1.

**core-displays-zones-drag-09** | `Sources/KokoCore/Displays/SlotRule.swift:45-66, 95-102` | `SlotRule.slots(of:rules:)`, `SlotRule.rule(for:in:)`
- Silent today: each display is classified by a first-match rule (UUID first across all rules, then the first rule whose `nameContains` is in the display's name). Silent facts: a display whose `name` is nil or empty matches by UUID only (`:97`); the name often arrives on a later observation, so a name rule matches one scan late and the combination (and so the saved arrangement and the workspace preferences) changes then; a rule with empty `nameContains` never matches (`:99`); two rules matching the same display are resolved by order with no warning; two displays matching one rule become `slot#0`, `slot#1` by position (`:60`), and equal origins sort arbitrarily (`sorted` is not stable); a display no rule matches is unclassified with no entry.
- Undiagnosable bug today: "the external monitor is shown as unclassified" (name not read yet? rule typo? the rule only has a UUID that changed?) or "my arrangement for Alienware + Built-in did not apply".
- Proposed line (Engine, after an `observed` event whose displays or activeProfile changed, or whose display names changed; data: `SlotRule.slots(of: state.displays, rules: activeRules)` and `SlotRule.rule(for:in:)` per display, both package-visible): category `events`, level `.notice`, one line per display: `#<index> display <dk> classified <built-in|rule <i> by <uuid|name>|unclassified: <name-unknown|no-rule-matches>> duplicates <n> overlapping-rules <yes|no>`. Private: `slot <slot> name <display name> nameContains <text>`.
- Reaches the day file: yes. Volume: rare (only when classification changed since the last line).
- Priority: P1.

**core-displays-zones-drag-10** | `Sources/KokoCore/Displays/DisplayProfile.swift:26-36`, `Sources/KokoCore/Displays/SlotRule.swift:24-30` | `DisplayProfile.init(from:)`, `SlotRule.init(from:)`
- Silent today: (a) `try? container.decodeIfPresent([String: String].self, forKey: .preferredDisplays)` (`:28`) swallows any decode failure: a hand edit that makes the object hold a non-string drops every preference of that profile. (b) A preference key that is not an `Int` in `AppRule.numbers` is dropped (`:34`). (c) Two keys that parse to the same number (`"1"` and `"01"`) collapse with `uniquingKeysWith: { first, _ in first }` over a dictionary, whose iteration order is random between launches, so which slot wins is nondeterministic (`:35`). (d) `rules` uses `try container.decodeIfPresent([SlotRule].self, ...)` (`:31`), and `SlotRule.init(from:)` (`:24-30`) requires `slot` to be a string, so one malformed rule throws and fails the whole profile; the caller (`UserSettings+Codable.swift`, `profiles` is read with `try?`) then drops all profiles and the active profile, and `LiveSettingsFile.load` logs nothing about it.
- Undiagnosable bug today: "my display profiles disappeared after I edited settings.json" and "workspace 3 lost its preferred display". No line anywhere says which entry was refused.
- Proposed line (platform: `LiveSettingsFile.load`, from a decode report): category `settings`, level `.error` for a lost profile or all profiles, `.notice` for a dropped preference. Public text: `settings: profile #<i> unreadable, all profiles dropped (<decoding error kind>, key <last coding key>)`; `settings: profile #<i> preferredDisplays unreadable, <n> preference(s) dropped`; `settings: profile #<i> preference key <key> not a workspace number, dropped`; `settings: profile #<i> preference keys <a> and <b> both mean workspace <n>, kept <a>`. Private: `profile <name>`. How the core reports without logging: add a reference-type `DecodeReport` (Sendable, lock-guarded) passed through `decoder.userInfo[...]`, the same way `decodeReportingHotkeys` already carries `hotkeysError`; the core appends notes, `LiveSettingsFile` logs them. For (c) make the choice deterministic (sort keys) as a separate fix.
- Reaches the day file: yes; needs `settings` routed to EventLog (it is not today) or the lines written through `EventLog` from `LiveSettingsFile`. Volume: rare (settings load and each settings reload).
- Priority: P1.

**core-displays-zones-drag-11** | `Sources/KokoCore/Zones/TemplateAccordion.swift:33-50`, `Sources/KokoCore/Zones/Template.swift:25-31` | `TemplateAccordion.decode`, `Template.init(from:)`
- Silent today: a missing or malformed `accordions` list is none (`:36`, `try?`); each entry that does not decode (unknown direction such as `"diagonal"`, missing key) is dropped (`:49`, `try?`); an entry that names zone 0 or a zone above the count is dropped, and a second mark on the same zone is dropped (`:38-40`). The same function reads variants (`VariantDefinition.swift:36`). `Template.init(from:)` also accepts zones with any numbers: negative sizes, `w` above 1 and an empty `zones` array pass (no validation in `ZoneRect`), which later give zones nobody can drop on.
- Undiagnosable bug today: "my accordion zone in the custom template stopped being an accordion" or "the template lists zero zones".
- Proposed line (platform: `LiveSettingsFile.load`, from the decode report in gap 10): category `settings`, level `.notice`: `settings: template #<i> accordion mark <k> dropped (<undecodable|zone out of range 1..<n>|duplicate zone>)`, `settings: template #<i> accordions not a list, none kept`, `settings: template #<i> has <n> zones, <k> with size not in 0...1`. Same for `variants` (`variant <number>/<index>`). Private: `template <name>`.
- Reaches the day file: yes (see gap 10 for routing). Volume: rare.
- Priority: P1.

**core-displays-zones-drag-12** | `Sources/KokoCore/Displays/FocusBorderSettings.swift:49-67`, `Sources/KokoCore/Displays/BarTopInset.swift:10-13`, `Sources/KokoCore/Zones/AccordionPadding.swift:8-10` | `color(fromDefaultsValue:)`, `width(fromDefaultsValue:)`, `BarTopInset.points`, `AccordionPadding.isValid`
- Silent today: a bad `focusBorderColor` (wrong length, no `#`, signed, not a string) becomes nil, which means "no border" (`:50-54`), so the border vanishes with no message. A bad width becomes 3 pt (`:66`). A non-numeric or non-finite `barTopInset` becomes 0 (`BarTopInset.swift:11-12`); a negative one passes through. These run at first launch on the `defaults` keys (`UserSettings.swift:141-143`, called from `LiveSettingsFile.load` `:48-52`) and on every `settings.json` decode (`UserSettings+Codable.swift:24-25`). `AccordionPadding.isValid` makes the settings decode fall back to the default (`UserSettings+Codable.swift:30`) and makes `WorkspaceState+Accordion.swift:165` and `Engine+Settings.swift:33` refuse a change with no line (`FocusBorderSettings.isValidWidth` likewise at `Engine+Settings.swift:14`).
- Undiagnosable bug today: "the focus border is gone since I edited settings.json" (typo in the hex), "the bar inset is 0 although I set `barTopInset`" (string with a unit), "the accordion padding reset".
- Proposed line (platform: `LiveSettingsFile.load` for the first-launch copy and the decode report for `settings.json`; Engine for refused setters): category `settings`, level `.notice`: `settings: focusBorderColor not a #RRGGBB or #RRGGBBAA value, border off`, `settings: focusBorderWidth not a finite positive number, using 3`, `settings: barTopInset not a finite number, using 0`, `settings: accordionPadding not a finite non-negative number, using 30`; first launch: `settings: first launch copied defaults: focusBorder <on|off> width <n> barTopInset <n>` (then it is known that the owner's old `defaults` values were imported). Engine setters: `setFocusBorderWidth refused: <value> is not a finite positive number`, `setAccordionPadding refused: ...`. The rejected raw value is private (`<type of raw>` public only).
- Reaches the day file: yes (routing as in 10). Volume: rare.
- Priority: P1.

**core-displays-zones-drag-13** | `Sources/KokoCore/Displays/SavedArrangement.swift:43-69` | `SavedArrangement.renamingSlot(_:to:in:)`
- Silent today: `koko display-rule rename` re-keys every saved arrangement of a profile (`WorkspaceState+Handle.swift:175`). Three silent losses: (a) a re-keyed arrangement that meets a stale one under the new combination name overwrites it (`:67`, documented as "the re-keyed one is kept"), so a saved arrangement is destroyed; (b) `renamed(_:)` merges `shown` and `displays` keys with `uniquingKeysWith: { a, _ in a }` (`:48`), so two slots that become the same name keep one value; (c) the held-versus-combination heuristic (`:53-56`) falls back to splitting the combination on commas when the arrangement's own slots do not reproduce it, which mis-splits a slot name containing a comma.
- Undiagnosable bug today: "after renaming the slot my saved arrangement for that monitor combination is gone" (overwritten) or "has two workspaces on one slot".
- Proposed line (Engine, at the `displayProfilesChanged` event, by diffing `before.savedArrangements` and `state.savedArrangements` per profile): category `events`, level `.notice`: `#<index> savedArrangements profile <i> rename: combinations <n> -> <m> rekeyed <k> overwritten <j> kept <p>`, and `.error` when `overwritten > 0`: `#<index> savedArrangements profile <i>: a saved arrangement was overwritten by a rename`. Private: `profile <name> combinations [<strings>] old <slot> new <slot>`. Better: have `renamingSlot` return `(result, overwritten: [String])` so the core says which combination was lost.
- Reaches the day file: yes. Volume: rare.
- Priority: P1.

**core-displays-zones-drag-14** | `Sources/KokoCore/Displays/SavedArrangement.swift:81-89`, `Sources/KokoCore/Displays/DisplayID.swift:42-44`, `Sources/KokoCore/Displays/DisplayConfigurationID.swift:18-27`, `Sources/KokoCore/Zones/ZoneID.swift:13-27` | Codable of the runtime state
- Silent today: the whole `state.json` is decoded with throwing calls, so one bad entry fails the whole file, which `Engine.readRuntimeState` then sets aside and koko launches fresh with no workspaces. Triggers inside this slice: `savedAt` that is a string but not ISO 8601 (`:86-88`, `try Date(...)`), a missing `shown`, `displays` or `workspaces` key (`:83-85`), a dictionary key that is not `<uuid>#<int>` (`DisplayID.init?(codingKey:)` returns nil, which the decoder turns into a thrown error), a `ZoneID` dictionary key that is not an integer, a `Zone` with an `accordion` raw value an older or newer build does not know. The log line (`Engine+RuntimeState.swift:21,138`) prints `type`, `code` and the private error text, so the public log cannot name the failing key.
- Undiagnosable bug today: "I opened koko and all my workspaces were gone" with only `runtime state unreadable, set aside: DecodingError 4865` in the unified log.
- Proposed line (Engine+RuntimeState, `readRuntimeState`'s catch): category `runtime-state`, level `.fault`, public: `runtime state unreadable, set aside: <DecodingError case: keyNotFound|typeMismatch|valueNotFound|dataCorrupted> at depth <n> key <last coding key if not user-typed> type <expected type>`. Private: `path <full coding path>`. Also write it through `EventLog` so it lands in the day file, since a lost state is the highest-value event in the whole app.
- Reaches the day file: yes (needs the EventLog route). Volume: rare.
- Priority: P1.

### P2

**core-displays-zones-drag-15** | `Sources/KokoCore/Displays/DisplayID.swift:28-36`, `Sources/KokoCore/Displays/SlotRule.swift:60-62` | `DisplayID.identify`, `SlotRule.slots` duplicate handling
- Silent today: two displays with the same UUID get `index` from the count of same-UUID displays whose `(x, y)` is strictly less. Two identical monitors at the same origin (mirrored, or a transient frame during a hot-plug) both get index 0: two displays with one `DisplayID`, which then collides in `desk.shown` and `[DisplayID: ...]` dictionaries. `SlotRule.slots` has the same tie (`sorted` on equal origin is not stable), so `rule#0` and `rule#1` can swap between observations.
- Undiagnosable bug today: "with two identical monitors the workspaces swap sides after waking the Mac".
- Proposed line (platform: `LiveDisplayProvider.swift:45`, where `identify` is called; data: the returned ids): category `displays` (check the existing category name there), level `.error` when `Set(ids).count != ids.count`: `displays: <n> displays share the id <dk> (same UUID and same origin)`. And on every change of the display set, one `.notice`: `displays: <n> connected [<dk> main <yes|no> built-in <yes|no>, ...] configuration <config id>`; private: `names <list>`, `frames <list>`.
- Reaches the day file: yes (via EventLog). Volume: rare.
- Priority: P2 (P1 for the duplicate-id error line).

**core-displays-zones-drag-16** | `Sources/KokoCore/Displays/Display.swift:43-45`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:108, 120, 125, 111, 123, 132` | `keptBelowBar`
- Silent today: with `barTopInset > 0` a frame whose top is above `visibleFrame` is moved down and shortened. The drop returns `.restore(... frame: placed)` only when `placed != grab.frame`, so the clamp is visible only as an extra restore. The same helper runs in the observed rule (`WorkspaceState+Observed.swift:517`), restore (`WorkspaceState+Switch.swift:432`) and relaunch (`WorkspaceState+Relaunch.swift:245`), so a window that "jumps down" has four possible causes with no line.
- Undiagnosable bug today: "my window snaps below the bar when I drop it high".
- Proposed line: in the 01 outcome, `bar-clamped <yes|no>` (public) plus private `from <frame> to <frame>`. For the other callers, the Engine logs the effect list (cross-cutting note A).
- Reaches the day file: yes (inside the 01 line). Volume: per drop.
- Priority: P2.

**core-displays-zones-drag-17** | `Sources/KokoCore/Drag/FocusBorderModel.swift:18-31` | `FocusBorderModel.init(_ state:)`
- Silent today: the border is hidden for nine different reasons folded into one `guard`: a drag is under way, the desk is not in the normal view, nothing is focused, the focused window is not tracked, it is left alone, it is not `.shown` (parked), it is a member of no workspace, its workspace is shown on no display, and its placement in the current configuration is not a zone (a free window or no arrangement). A window with `binding.windowID == nil` gets a border that cannot be ordered above it (`:30`).
- Undiagnosable bug today: "the focus border is missing on this window" (free placement? left alone? workspace not shown?).
- Proposed line (platform `FocusBorder.swift`, in `draw(_:)`, when the model changes; needs a pure `FocusBorderModel.hiddenReason(for: state)` or an extra stored `reason` in the model, equal in logic to the guard): category `focus-border` (new), level `.debug`: `focus border <shown window <wk>|hidden: <drag|view|no-focus|untracked|left-alone|not-shown|no-workspace|workspace-not-shown|not-in-zone>>`.
- Reaches the day file: no (change-only but one per focus change, hundreds a day; `.debug` is enough; the lead may promote the hidden-reason lines to `.info`). Volume: per focus change.
- Priority: P2.

**core-displays-zones-drag-18** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:203-210` | `zones(on:)`
- Silent today: returns `[]` when the display is not connected, shows no workspace, or the shown workspace has no arrangement or no layout for `currentConfiguration` (the layout is optional per configuration). Then `highlight` is nil (`:269`), the overlay draws nothing and the drop becomes a free placement. This is the place a display-combination change shows up: a workspace that never had an arrangement for the new combination has no zones until one is created.
- Undiagnosable bug today: "no zones show on the second monitor after I reconnected it" (no layout under this configuration, as opposed to the pointer service not running).
- Proposed line (Engine in the 01 drop line and the transition line 07: `zones-on-cursor-display <n>`; platform ZoneOverlay on model change): category `events`, level `.notice` in the drop line (public: `zones <n> config <config id>`); `.debug` in the overlay (see 21).
- Reaches the day file: yes (inside the drop line). Volume: per drop.
- Priority: P2.

**core-displays-zones-drag-19** | `Sources/KokoCore/Drag/WindowUnderCursor.swift:14-31`, called at `Sources/KokoPlatform/Pointer/PointerService.swift:178, 181` | `windowUnderCursor`, `windowsNearCursor`
- Silent today: the grab is the first layer-0 window in CG order whose bounds contain the point, minus `skipped` (the focus border panel and similar). Panels at other layers are passed over; `nil` over the bare desktop, and also `nil` when the window under the cursor is at a layer other than 0 (a floating palette), which koko then treats as a desktop click and, in 06, as `desktopClickDisplay`. `windowsNearCursor` lists every layer-0 window within 6 pt for resize hand-over, in order; which one is chosen later is decided in PointerService.
- Undiagnosable bug today: "dragging this window tracks the one behind it" (a transparent overlay at layer 0 not in `skipped`) or "a click on a floating panel was treated as a desktop click".
- Proposed line (platform, `PointerService.handle(.down)`, after `:178-181`): category `pointer`, level `.debug`: `down grabbed <pid>:<windowID|none> list <n> windows skipped <k> near <m> [<windowID>,...]`. Private: `bounds <rect>`.
- Reaches the day file: no (per click, `.debug`). Volume: per click.
- Priority: P2.

**core-displays-zones-drag-20** | `Sources/KokoCore/Displays/Display.swift:22-24` | `Display` CodingKeys
- Silent today: `barTopInset`, `name` and `isBuiltIn` are not saved. A display restored from `state.json` has `name == nil` and `isBuiltIn == false` until the first observation. Anything that runs before that (the launch profile choice `chooseProfile(among: displays)` in `WorkspaceState+Handle.swift` `:~178-179`, slot classification) sees the built-in panel as an unclassified display with no name, and a name rule matches nothing. Whether this window is reachable depends on whether the first event is the `profiles` event or an observation (check; the code comment at Engine.swift ~490 says "the unlaunched core drops these", which suggests it is guarded).
- Undiagnosable bug today: "the built-in display shows up as unclassified right after launch and my saved arrangement does not apply".
- Proposed line (Engine, at the launch event, `isFirst` path): category `events`, level `.notice`: `launch displays from state.json [<dk> built-in <yes|no> named <yes|no>, ...] profile <kept|chosen|none>`.
- Reaches the day file: yes. Volume: once per launch.
- Priority: P2 (confirm the window exists first; drop if the Engine guards it).

### P3

**core-displays-zones-drag-21** | `Sources/KokoCore/Drag/ZoneOverlayModel.swift:25-49` | `ZoneOverlayModel.init(_ state:)`
- Silent today: the overlay shows nothing, or one display's zones, depending on four things: drag is a move without ⇧, the dragged window is `.shown`, the cursor is on a display (else `snapping` is nil and a normal view shows nothing), and `desk.view` (show all shows nothing, build mode shows the build display). `highlighted` is nil when the highlighted `ZoneID` is no longer in the display's zones (`:47`). It draws one display at a time, so a drag across displays swaps the overlay with no log.
- Undiagnosable bug today: "the overlay is on the wrong monitor" or "no highlight although the cursor is in a zone".
- Proposed line (platform `ZoneOverlay.swift:48`, change-only): category `overlay` (new) or reuse `pointer`, level `.debug`: `overlay <hidden|display <dk> zones <n> highlighted <i|none>> view <normal|building|all> drag <idle|armed|moving|resizing> shift <yes|no>`.
- Reaches the day file: no. Volume: per drag (changes only, not per move).
- Priority: P3.

**core-displays-zones-drag-22** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:265-284` (and `:242`, `:249` where it is called) | `highlight(at:replacing:)`
- Silent today: the highlighted zone changes only after the cursor passes the 6 pt hysteresis (`highlightInset`); returns nil on no display under the cursor (`:267`) or no zone under it (`:269`). Whether the highlight held, moved or cleared is invisible.
- Undiagnosable bug today: "the highlight flickers at a shared zone edge" or "the zone I was over was not the one I dropped in".
- Proposed line (Engine, from `before.drag` vs `state.drag`, only when the highlight changed): category `events`, level `.debug` (never above `.debug`, it is a per-mouse-move path): `#<index> pointer highlight <zid|none> -> <zid|none> display <dk|none>`.
- Reaches the day file: no. Volume: a few per drag.
- Priority: P3.

**core-displays-zones-drag-23** | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:24-37` | `track(.shiftChanged)`
- Silent today: ⇧ changes the drop rule (no snap, free placement; no divider move on a resize), and the event is silently ignored when the drag is idle. The value that decides the drop (`grab.isShiftDown`) is only visible in 01's line.
- Proposed line: the `shift <yes|no>` field of the 01 and 07 lines; plus `.debug` `#<index> pointer shift <yes|no> drag <kind>` when it changes during a drag.
- Reaches the day file: via 01. Volume: rare per drag.
- Priority: P3.

**core-displays-zones-drag-24** | `Sources/KokoCore/Zones/ZoneGeometry.swift:23-28`, `Sources/KokoCore/Zones/ZoneGeometry+Accordion.swift:10-25` | `inset`, `accordionFrame`
- Silent today: the zone gap is reduced so a zone keeps at least 120 pt; the accordion padding is reduced so the front window keeps at least 120 pt on its axis; with `count <= 1` or `padding <= 0` the zone is returned whole. The frames that the Engine later restores are therefore not the nominal zone minus the configured gap or padding, with no record of the shortfall. (`gap` is 0 in every caller found in `Sources/`; `accordionFrame` is called from `WorkspaceState+Accordion.swift:47`.)
- Undiagnosable bug today: "the accordion windows are closer together than my padding setting".
- Proposed line: no log inside the pure function. The platform's restore log (dispatcher) writes `restore window <wk> frame <rect>` at `.debug` with the frame private, and the Engine adds `accordion zone <zid> index <i>/<n> step <pt>` at `.debug` when `step < padding`. Data: recompute `min(padding, max((side-120)/(count-1), 0))` at the caller, or return the applied step from a variant of `accordionFrame`.
- Reaches the day file: no. Volume: per restore of an accordion zone.
- Priority: P3.

**core-displays-zones-drag-25** | `Sources/KokoCore/Displays/DisplayNames.swift:20-61` | `DisplayNames.display`, `parts`
- Silent today: a display with no slot and no usable name reads `Unnamed display`; a combination that does not match the connected displays is shown in stored order with display keys reading `Unnamed display`. This text is what the HUD, status menu and Settings show, so "which display" cannot be told from the screen.
- Proposed line: none in the pure formatter. The display-change line of gap 15 logs `named <yes|no>` per display, which is the data this text hides.
- Reaches the day file: via 15. Volume: rare.
- Priority: P3.

### No gap (read, nothing decided silently)

`AccordionDirection.swift`, `BuiltInTemplates.swift`, `Clamped.swift` (no caller found outside the Plonk copy), `FractionRect.swift`, `Zone.swift`, `ZoneID.swift` (except its codable key in 14), `ZoneLayout.swift` (the `zone(overlappingMost:)` nil-with-no-zones case is covered by its callers in `Arrangement.swift:77,93` and `WorkspaceState+Variants.swift:109`, other slices), `ZoneRect.swift`, `ZoneGeometry+Cursor.swift` (smallestZone nil is gap 22), `SavedWorkspace.swift`, `DisplayDirection.swift`, `DragTuning.swift` (constants in code, no setting), `ZoneGeometry.swift` `nearest`/`neighbour`/`covered`/`overlaps`/`union` (no caller in `Sources/`; dead code to mention to the owner, not to log).

## 4. Cross-cutting notes for the lead

A. Log the effect list, not just its count. Every core-slice gap that ends in "a restore was or was not emitted" is hidden by `effects <n>`. Extend `EventLogLine.processed` with a short kind list at `.debug` (`effects 2 [restore w12, announce]`) and keep the existing `effects <n>` text unchanged for the e2e oracle (`e2e/src/oracles/events.ts`): append the list after the count or write a second line.

B. A decision-trace channel is the lowest-cost way to get reasons out of the core. `handle(_:acceptedFreePlacement:)` already has the precedent. Add one more `inout` (for example `DecisionTrace`, an append-only array of small enums, `Sendable`, no strings, no os import) and let the Engine render it with public/private parts. It keeps `WorkspaceState` equality and the runtime state untouched (no stored transient field). This one mechanism covers 01 to 07 and 08, and the other core auditors' refusal gaps.

C. A settings/state decode report. `decodeReportingHotkeys` is the existing shape. Generalise it: a lock-guarded `DecodeReport` in `decoder.userInfo`, appended to by `try?` sites in `DisplayProfile`, `TemplateAccordion`, `Template`, `UserSettings+Codable` (profiles, templates, colour, width, padding, waiting-place times, fill tolerance), `VariantDefinition`, `AppRule.decode`. `LiveSettingsFile.load` and `Engine+RuntimeState` print it. This fixes gaps 10, 11, 12 together and every `try?` in `UserSettings+Codable.swift` (outside this slice, same pattern, none reported today).

D. Routing: `settings`, `runtime-state` and `pointer` lines never reach the day files (only `events` and `socket` do). For lost-setting and lost-state events (10 to 14), route through `EventLog` (or add those categories to the EventLog allow-list) so they survive past the unified log's 16 hours.

E. Privacy decisions to confirm: profile names, slot names and `nameContains` are user typed (private under SW-28), display names from macOS are treated as private here, display keys (`uuid#n`) and rule indices are public. Without a public rule index or profile index, a day file line cannot say which profile or rule; the proposals use indices for that reason.

F. Never above `.debug` in the per-mouse-move path: `track(.dragged)`, `follow`, `highlight` and `ZoneOverlayModel` are all per-move or per-state-change. The proposals log only transitions (armed to moving or resizing, highlight change, overlay change) and the single drop.

G. Dead code: `ZoneGeometry.nearest`, `.neighbour`, `.covered`, `.overlaps`, `.union` and `Comparable.clamped(to:)` have no caller in `Sources/`; mention to the owner, do not instrument.

H. Nondeterminism worth fixing together with its log: `DisplayProfile.init(from:)` `uniquingKeysWith: first` over a dictionary and `SlotRule.slots` sorting by equal origin both depend on iteration order or unstable sort, so a log line is the only way to see which won.
