# Logging audit: core-arrangements-membership-misc (core)

Auditor slice: saved arrangements, accordion, membership, app rules, build mode, reorder/renumber, show all, cycle zone, profile choice, and the small value types of `Sources/KokoCore/Workspace/`. No file was edited. All paths below are relative to the repo root.

How the day file sees these rules today (re-checked):
- `Engine.process` (Sources/KokoPlatform/Engine/Engine.swift ~L396-433) writes one `events` line per event: `#n <kind> queued q [displays changed|same] [shown [..] -> [..]] effects N`. `EventLogLine.kind` prints `saveArrangement`, `applyArrangement`, `removeArrangement`, `cycleZone`, `reorderWorkspace right|left`, `renumberWorkspace <id> to <n>`, `rename <id>`, `showAll`, `setBuildMode <bool>`, `setAccordion zone id <z> <dir|none>`, `setAccordionPadding <points>`, `applyTemplate to <id> zones <n>`, `chooseTemplate display <key> zones <n>`. None of them says whether the rule did anything: a refused rule and a done rule that returns `[]` both print `effects 0`.
- `Engine+Command.swift` and `Engine+Settings.swift` contain no log call at all (grep for `eventLog.`, `Logger`, `.log(` is empty). A `CommandReply.Failure` from `CommandResolver.resolveArrangement` etc. is shown to the user but not logged. So the core guards below are the only record that could exist for the hotkey, URL, menu and display-change paths.
- HUD text is logged in `LiveHUD.swift:53` as `announce on <screen>` (public) + the text (private). The day file drops private, so every refusal that reaches the user only as an `Effect.announce` ("Already last", "Finish build mode first (⌃⌥⌘M)", "<name> has no number", "<combo>: no saved arrangement", "Saved arrangement: <ws> no longer exists, skipped") is absent from the day file except for "an announce happened on screen X".
- The e2e parser (e2e/src/oracles/events.ts) turns any line that does not match its four regexes into `{type: "other"}`. A new line shape that does not end in `effects <n>`, does not start with `hotkey `/`url `/`announce on `/`dropped park of window ` is safe. A public suffix glued onto `announce on <screen>` is NOT safe: the regex `^announce on (.+?)(?:: .*)?$` would read the suffix as part of the screen name.
- Equatable / Codable: `WorkspaceState` already has transient fields (`drag`, `eligibility`, `focusHistory`, `focusedWindow`, `focusedDisplay`, `accordionPadding`, ...) that are not encoded. A transient decision trace fits that pattern.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift | 193 |
| Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift | 169 |
| Sources/KokoCore/Workspace/WorkspaceState+Membership.swift | 164 |
| Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift | 139 |
| Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift | 137 |
| Sources/KokoCore/Workspace/WorkspaceState+Reorder.swift | 77 |
| Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift | 44 |
| Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift | 31 |
| Sources/KokoCore/Workspace/WorkspaceState+ProfileChoice.swift | 28 |
| Sources/KokoCore/Workspace/Workspace.swift | 139 |
| Sources/KokoCore/Workspace/Arrangement.swift | 99 |
| Sources/KokoCore/Workspace/Frame.swift | 45 |
| Sources/KokoCore/Workspace/DragState.swift | 40 |
| Sources/KokoCore/Workspace/IDCounters.swift | 30 |
| Sources/KokoCore/Workspace/MemberID.swift | 29 |
| Sources/KokoCore/Workspace/Member.swift | 13 |
| Sources/KokoCore/Workspace/WorkspaceID.swift | 21 |
| Sources/KokoCore/Workspace/BundleID.swift | 20 |
| Sources/KokoCore/Workspace/IdentifierCodingKey.swift | 19 |
| Sources/KokoCore/Workspace/ReorderDirection.swift | 5 |
| Total | 1442 (20 files, all read in full) |

Also read for context only (not in the slice, not audited): WorkspaceState+Handle.swift (head), WorkspaceState+Observed.swift (L255-290, L395-440), WorkspaceState.swift (L160-260), WorkspaceState+Variants.swift `activateVariant` signature, Effect.swift, EventLogLine.swift, Engine.swift `process`, Engine+Menu.swift, Engine+Settings.swift (arrangement part), CommandResolver.resolveArrangement, AccordionPadding.swift, e2e/src/oracles/events.ts.

## 2. Existing logs

The slice has no log call: KokoCore imports no `os` and none of the 20 files uses Logger, print, NSLog or os_log (the one grep hit for `print(` is `Fingerprint(` at WorkspaceState+Membership.swift:29, a false positive).

| file:line | category | level | public | private | reaches day file? | problem |
|---|---|---|---|---|---|---|
| (none) | - | - | - | - | - | - |

The slice is reached only through the Engine's per-event line and the HUD line (see top). The only "log-like" outputs the core produces are `Effect.announce` strings (SavedArrangements L76/L88/L122/L130, Reorder L10/L13/L57, BuildMode L61, ShowAll L31/Handle, AppRules L136, ProfileChoice L26). They reach the unified log only as private text (LiveHUD) and never reach the day file except as `announce on <screen>`. Problem: every reason a rule refused, and every skipped workspace, is only in the private part.

## 3. Gaps, ordered by priority

Design assumption used by the proposed lines: the core cannot log, so each gap says either "return value" (the rule returns a small value with the reason, as `restoreSavedArrangementOnDisplayChange` already returns a line), "Engine diff" (the Engine compares `before`/`state` and logs, which needs no core change), or "trace" (see section 4: a transient `[DecisionNote]` on `WorkspaceState`, reset at the start of `handle`, filled by the rules, written by the Engine right after the `processed` line with the same `#index`). All public texts use ids, counts, display keys, directions and reason codes only. Names, titles, bundle ids, profile names, combination strings and slot names are private.

Common Engine form of every line below: category `events`, prefix `#<index> note ` so the line pairs with the `processed` line of the same event.

### P1

#### core-arrangements-membership-misc-01
- file:line: WorkspaceState+SavedArrangements.swift:86-90 (`restoreSavedArrangementOnDisplayChange`), called from WorkspaceState+Observed.swift:272.
- symbol: `restoreSavedArrangementOnDisplayChange()`.
- Silent today: with no active profile (L87) it returns nil and no restore is tried. With no saved arrangement for the combination (L88) the only trace is the HUD line, private in the log. When it did restore, nothing says so: the `processed` line shows `displays changed`, `shown [...] -> [...]` and `effects N`, which cannot tell "restored arrangement X" from "plain display-change re-assert".
- Undiagnosable bug: "I plugged in my monitor and my layout did not come back." The log cannot say whether there was no profile, no saved arrangement for that combination, or an arrangement that was restored and then partly skipped.
- Proposed line: `#<n> note displayChange arrangement skipped: no active profile` / `... arrangement none saved for combination (profile <profileIndex>, saved combinations <k>)` / `... arrangement restored workspaces <r> skipped <s> displays changed <d>`. Category `events`, level `.notice` (a display change is rare). Private: combination title, profile name.
- Who logs: Engine, from a return value: change the function to return an enum (`.noProfile`, `.noneSaved`, `.restored(lines, restoredCount, skippedCount)`) and keep the HUD line as the enum's payload. Profile index is the position in `displayProfiles` (the Engine has it).
- Day file: yes.
- Volume: rare (once per display connect/disconnect).
- Priority: P1.

#### core-arrangements-membership-misc-02
- file:line: SavedArrangements.swift:120-134 (skipped workspace L121-123, skipped variant L127-131), line texts L122 and L130, returned L191; used by `applySavedArrangement` L74-76.
- symbol: `restore(_:)`.
- Silent today: a saved workspace that no longer exists, or whose saved variant name no longer exists, is skipped and only a HUD line names it (workspace name, private). Its saved layout is not restored and its slot keeps whatever it shows.
- Undiagnosable bug: "after applying my arrangement workspace 3 still has the old layout" - the day file has no record that workspace 3 was skipped and why (gone vs variant renamed/deleted).
- Proposed line: `#<n> note arrangement skipped workspace <workspaceId> reason gone` and `#<n> note arrangement skipped workspace <workspaceId> reason variantGone variant <savedVariantIndex>`. `.notice`. Private: workspace name, variant name.
- Who logs: Engine from a `[RestoreSkip]` value returned by `restore` next to (or instead of) the `[String]` lines: `RestoreSkip { workspace: WorkspaceID, reason: .gone | .variantGone(savedIndex: Int) }`. The line strings can be derived from it in one place.
- Day file: yes. Volume: rare (0-9 lines per restore).
- Priority: P1.

#### core-arrangements-membership-misc-03
- file:line: SavedArrangements.swift:141-162 (kept set L141-145, loop L147-162; skip branches: `kept.contains` / no slot / slot not saved / `desk.shown[display]` nil / `current != target` false L148-150, and `kept.contains(other)` L152, swap L153-157, takeover L158-161).
- symbol: `restore(_:)`, desk part.
- Silent today: for each display the code picks between "show the saved workspace", "keep what is shown" (already the saved one; display has no slot; slot absent from the save; saved workspace skipped/gone; other display holding it is kept) and "swap with the other display that showed the target". Only the net result (`shown` before/after) is logged, and only when it changed; the reason a display was NOT changed is never visible.
- Undiagnosable bug: "after reconnecting, the external display shows workspace 2 but the saved arrangement said 5" - was 5 gone, was the display unslotted, or was it held by a kept display? Not answerable.
- Proposed line, one per display: `#<n> note arrangement display <displayKey> slot <slotKey> shows <current> want <target|none> -> <set|swap with <otherKey>|kept: alreadyShown|noSlot|slotNotSaved|targetSkipped|otherDisplayKept>`. `.notice`. Display keys and slot keys are not user-typed names in the unclassified case but a slot rule can be named by the owner, so print the slot as a count-free `slot named`/`slot unnamed` flag only: public `slot <index in slotKeys sort order>`; private: slot name.
- Who logs: Engine from a `[RestoreDisplayDecision]` returned by `restore` (display, workspace before, wanted, outcome enum).
- Day file: yes. Volume: rare, N displays per restore.
- Priority: P1.

#### core-arrangements-membership-misc-04
- file:line: SavedArrangements.swift:165-178 (`display(for:)` fallbacks L168-169, `moved` L171-178 with `Self.frame(_:keptOn:)` clamp L177), L186 (`filter { members[$0.key] != nil }`), L187 (remembered replaced), L188-189 (variant arrangement replaced, `activateVariant` result discarded with `_ =`).
- symbol: `restore(_:)`, placement part.
- Silent today: a saved placement whose saved display no longer has a slot, or whose slot no display has, silently moves to the saved display id if connected, else to the main display (`?? saved`, `?? main`). A free frame off its display is re-centred. Placements of members no longer in the workspace are dropped. The workspace's active variant switches to the saved one. The `[Effect]` that `activateVariant` returns is thrown away (placements for members with no saved placement are decided inside it). None of this shows in the log.
- Undiagnosable bug: "apply arrangement put all my windows on the laptop screen" (display fell back to main) and "a window I had zoned came back free in the middle" (frame clamp / dropped placement).
- Proposed line, one per restored workspace: `#<n> note arrangement workspace <workspaceId> variant <fromIndex> -> <toIndex> placements <kept> droppedNoMember <d> displayFallbackToMain <m> displayFallbackToSaved <s> recentred <c>`. `.notice` when any of d/m/s/c > 0, else `.info`. No private part.
- Who logs: Engine from a `[RestoreWorkspaceReport]` returned by `restore` (counts accumulated in the `moved` closure and filter).
- Day file: yes when non-zero. Volume: rare, up to 9 per restore.
- Priority: P1.

#### core-arrangements-membership-misc-05
- file:line: SavedArrangements.swift:117 (`guard let main = mainDisplay else { return [] }`).
- symbol: `restore(_:)`.
- Silent today: with no main display the whole restore is a no-op, returning no skip lines, so callers (L74-76, L89-90) behave as "restored, nothing skipped".
- Undiagnosable bug: "apply arrangement reported success but nothing moved" during a display transition.
- Proposed line: `#<n> note arrangement restore aborted: no main display`. `.error` (a state the reducer should not be in after launch). No private part.
- Who logs: Engine via the same `RestoreOutcome` as gap 01 (add `.noMainDisplay`).
- Day file: yes. Volume: rare.
- Priority: P1.

#### core-arrangements-membership-misc-06
- file:line: SavedArrangements.swift:31 (`saveArrangement` guard: no active profile or no displays), L58-63 (`removeArrangement`: no profile; combination absent: no-op), L73 (`applySavedArrangement`: nothing saved or no profile), L76 (skipped lines announced).
- symbol: `saveArrangement(at:)`, `removeArrangement(for:)`, `applySavedArrangement()`.
- Silent today: the command path (`CommandResolver.resolveArrangement`) refuses these before the event, but its refusal is not logged either (Engine+Command / Engine+Settings have no logger). Through the menu or the Settings window the user gets a HUD/inline text; through a race (profile changed between resolve and handle, `arrangementReply` L164) the event reaches the core, hits the guard, and the `events` line reads `saveArrangement ... effects 0`, identical to a success.
- Undiagnosable bug: "I pressed Save arrangement, then reconnected the display and nothing came back" - the log cannot show that the save was refused (no profile) or that it was saved for combination X.
- Proposed line: Engine diff of `before.savedArrangements` vs `state.savedArrangements`: `#<n> note saveArrangement saved profile <profileIndex> workspaces <w> displays <d> shownSlots <s> replaced <true|false>`; `#<n> note saveArrangement refused: noProfile|noDisplays`; `#<n> note removeArrangement removed|nothingToRemove`; `#<n> note applyArrangement nothingSaved|noProfile|applied workspaces <r> skipped <s>`. `.notice`. Private: combination, profile name.
- Who logs: Engine (needs no core change for saved/removed: diff `savedArrangements` and `activeProfile`); applied/skipped counts come from the gap 01-04 value.
- Day file: yes. Volume: rare (user action).
- Priority: P1.

#### core-arrangements-membership-misc-07
- file:line: WorkspaceState+Cycle.swift:12-17 (guard: no target display / display shows no workspace / no `lastFocused` / member has no window / window not tracked / no arrangement for the configuration / placement missing or `.free`), L26-28 (`stacked` has no eligible member).
- symbol: `cycleZone()`.
- Silent today: ⌃⌥⌘C returns `[]` for eight distinct reasons, documented only as "nothing changes". The `events` line is `#n cycleZone queued 1 effects 0`.
- Undiagnosable bug: "the cycle hotkey does nothing in my accordion zone" - front window free? alone? no `lastFocused` after relaunch? stack members parked/left alone?
- Proposed line: `#<n> note cycleZone nothing: <noTargetDisplay|noWorkspace|noFront|frontNoWindow|frontUntracked|noPlacement|frontFree|aloneInZone zone <z> eligible 0>` and, when it does cycle, `#<n> note cycleZone zone <z> from window <frontKey> to window <nextKey> stack <n>`. `.notice`. No private part.
- Who logs: Engine, from a `CycleOutcome` enum returned by `cycleZone` (or the trace). Note the success branch hands off to `focusShownMember(preferring:)` (Send.swift, other slice), which may fall back to another window; log the key actually focused (the `.focus` effect has it).
- Day file: yes. Volume: per hotkey press.
- Priority: P1.

#### core-arrangements-membership-misc-08
- file:line: WorkspaceState+AppRules.swift:9-13 (`ruledWorkspace`: not normal view / name prompt open / empty bundle id / no rule for the app / no workspace has the rule's number / the opening display already shows it).
- symbol: `ruledWorkspace(of:openedOn:)`.
- Silent today: an app rule that does not apply is indistinguishable from an app with no rule. Several reasons are user-visible: rule to a number with no workspace (deleted or never created), rule while build mode or the name prompt is open, app opened on the display that already shows the target workspace.
- Undiagnosable bug: "Slack should open in workspace 4 but opened where I was" - no rule applied? number 4 missing? build mode on?
- Proposed line: only when a rule exists for the app (avoid noise): `#<n> note appRule window <key> skipped reason <notNormalView|namePromptOpen|noWorkspaceForNumber <n>|alreadyShownOnOpenDisplay <displayKey>>` and, on success, `#<n> note appRule window <key> -> workspace <id> (rule number <n>)`. `.notice`. Private: bundle id.
- Who logs: Engine; `ruledWorkspace` must return a `RuleDecision` (`.applies(index)`, `.skipped(reason)`, `.noRule`) that the observation Decision carries to the Engine (the caller is in WorkspaceState+Observed.swift L398, outside this slice).
- Day file: yes. Volume: per new window of a ruled app.
- Priority: P1.

#### core-arrangements-membership-misc-09
- file:line: AppRules.swift:89 (left-alone newcomers filtered out of `joined`), L93-100 (`target` display: three-way pick shown display / preferred display if connected / `targetDisplay`), L104 (`guard owner, display else continue`), L109-111 (no seat for the app -> `continue`), L115 (placement set with `?.` optional chaining, no-op if the configuration has no arrangement), L119-120 (no decider, no owner, no target or target display not connected: returns `(…, nil)` without switching).
- symbol: `followAppRules(_:)`.
- Silent today: which display a rule's switch went to and why (shown, preferred, fallback), a rule with `switch` that never switched because the target display is gone, a left-alone ruled window ignored, a ruled window not zoned for lack of a seat.
- Undiagnosable bug: "the rule switched my other monitor" (preferred display vs where it was shown), and "rule with switch did nothing" (L119 guard).
- Proposed line: `#<n> note appRule switch workspace <id> on display <key> via <shown|preferred|targetDisplay>`; `#<n> note appRule switch dropped: <noTarget|targetNotConnected>`; `#<n> note appRule window <key> leftAlone not moved`; `#<n> note appRule window <key> zone <z> display <key>` (seat applied). `.notice` for the first three, `.info` for the zone line.
- Who logs: Engine from the trace / a returned struct (`followAppRules` already returns a tuple; add `notes`).
- Day file: yes. Volume: per ruled window.
- Priority: P1.

#### core-arrangements-membership-misc-10
- file:line: WorkspaceState+Membership.swift:10 (`joinWorkspace(shownOn:)` returns nil when the display shows no workspace), callers WorkspaceState+Observed.swift ~L408-414 (`guard let key = ..., seatsNewcomers else { continue }`).
- symbol: `joinWorkspace(shownOn:_:of:)`.
- Silent today: a new window on a display that shows no workspace is never tracked; nothing is logged, and a window that was admitted is not logged either (see gap 20).
- Undiagnosable bug: "a window koko ignores forever" - tracked or not? Joined which workspace?
- Proposed line: `#<n> note window opened on display <key> not tracked: display shows no workspace (pid <pid> windowID <id>)`. `.notice`. pid and CG window id are numbers; app name private.
- Who logs: Engine, from a returned list of untracked newcomers in the observation Decision (or Engine diff of `observation` candidates vs `state.windows`).
- Day file: yes. Volume: rare.
- Priority: P1.

#### core-arrangements-membership-misc-11
- file:line: Membership.swift:120-123 (`cross` returns silently when the window has no owner / no member / its display shows no workspace), L127-136 (three outcomes: same workspace, stays in a hidden workspace during show all, moves member to the workspace shown on the display), L137-140 (focus adopts the new display).
- symbol: `cross(_:to:at:)`.
- Silent today: a window dragged or moved to another display either changes workspace, stays in its workspace with a new free placement, or is ignored; the log shows only the observation line.
- Undiagnosable bug: "I moved a window to the other monitor and it vanished when I switched" (it moved workspace) vs "it didn't move workspace" (show-all branch) vs "ignored" (guard).
- Proposed line: `#<n> note cross window <key> to display <key> <movedMember from <wsA> to <wsB>|stayedSameWorkspace <ws>|stayedHiddenShowAll <ws>|ignored: <noOwner|noMember|displayShowsNothing>>`. `.notice`.
- Who logs: Engine (return a `CrossOutcome` from `cross`, collect in the observation Decision).
- Day file: yes. Volume: per crossing (rare, user-driven).
- Priority: P1.

#### core-arrangements-membership-misc-12
- file:line: Membership.swift:45 (`moveWindow` returns silently if the window or its member is missing), L92 (`moveMember` returns silently if the member is not in `source`), L104 (`windows[member.window]?.display =` is a no-op if the window is not tracked).
- symbol: `moveWindow(_:from:into:at:)`, `moveMember(...)`.
- Silent today: send, crossing, gather, bring-in and give-back call these and assume the move happened; a missing member leaves the state unchanged with no effect and no line. These guards are invariant breaks, not normal paths.
- Undiagnosable bug: "send window to workspace 3 did nothing" with `effects 0`, and the window still counted in the old workspace.
- Proposed line: `#<n> note invariant moveMember refused: member <id> not in workspace <wsId>` and `... moveWindow refused: window <key> <untracked|noMember>`. `.error`. No private part.
- Who logs: Engine via the trace (the only caller that can tell).
- Day file: yes. Volume: should be never.
- Priority: P1.

#### core-arrangements-membership-misc-13
- file:line: WorkspaceState+ProfileChoice.swift:11-14 (`chooseProfile(for:)`: locked session or no displays returns nil; same key+name set returns nil), L22-24 (`chooseProfile(among:)`: no profile matches, several match, or the chosen one is already active, all return nil), L25 (`activeProfile = chosen.name`).
- symbol: `chooseProfile(for:)`, `chooseProfile(among:)`.
- Silent today: the profile that governs slots, preferred displays and which saved arrangement applies changes without a day-file line (the `Profile: <name> (<display>)` HUD text is private). "None matched" and "several matched, kept the old one" are both nil, indistinguishable from "already active".
- Undiagnosable bug: "after docking, my profile did not switch" (zero matches vs ambiguous) and "my workspaces went to wrong displays after the dock" (the profile that was active).
- Proposed line: `#<n> note profile changed from <oldIndex|none> to <newIndex> (displays <count>)`; `#<n> note profile none matched displays <count> keeping <index|none>`; `#<n> note profile ambiguous matches <k> keeping <index|none>`; `.notice`. Profile indexes are positions in `displayProfiles`; name private.
- Who logs: Engine; `chooseProfile(among:)` returns `enum ProfileChoice { changed(String), unchanged, noMatch, ambiguous(Int) }`. `DisplayProfile.chosen` (other slice) must expose the match count.
- Day file: yes. Volume: rare (display set or name changes).
- Priority: P1.

#### core-arrangements-membership-misc-14
- file:line: WorkspaceState+Reorder.swift:9 (no target workspace -> `[]`), L10 (no number announce), L12-14 (Already last/first announce), L42-44 (`renumberWorkspace`: out-of-range number, unknown id, same number -> `[]`).
- symbol: `reorderWorkspace(_:)`, `renumberWorkspace(_:to:)`.
- Silent today: ⌃⌥⌘→/← and `koko renumber` can refuse for five reasons; three reach the user only as private HUD text, two (no workspace, same number/unknown/out of range) as nothing.
- Undiagnosable bug: "reorder hotkey didn't move my workspace" (already last? no number? target display shows nothing?).
- Proposed line: `#<n> note reorder refused: <noWorkspace|noNumber ws <id>|alreadyLast ws <id> number 9|alreadyFirst ws <id> number 1>` and `#<n> note renumber refused: <unknownWorkspace|sameNumber <n>|outOfRange <n>>`. `.notice`.
- Who logs: Engine from a `ReorderOutcome` returned or the trace.
- Day file: yes. Volume: per hotkey press.
- Priority: P1.

#### core-arrangements-membership-misc-15
- file:line: WorkspaceState+Accordion.swift:164-168 (`setAccordionPadding`: an invalid value (NaN, infinity, negative) is silently ignored).
- symbol: `setAccordionPadding(_:)`.
- Silent today: a lost setting. The event line prints the requested value (`setAccordionPadding -3.0 effects 0`) but not that it was rejected and that the previous value stays. The Settings value that persists and the one in use can differ.
- Undiagnosable bug: "accordion padding setting has no effect" after a hand-edited settings.json.
- Proposed line: `#<n> note accordionPadding rejected <value>: keeping <current>` (`.error`) and, on change, `#<n> note accordionPadding <old> -> <new>` (`.notice`).
- Who logs: Engine diff of `before.accordionPadding` vs `state.accordionPadding` against the event's value, no core change. Also log at the platform caller that reads settings.json (other slice) if the stored value is invalid.
- Day file: yes. Volume: rare.
- Priority: P1.

#### core-arrangements-membership-misc-16
- file:line: Accordion.swift:149-154 (`setAccordion`: not building / not the build display / display shows no workspace / zone not in the layout), L155 (same value is not detected, the write always happens).
- symbol: `setAccordion(_:zone:on:)`.
- Silent today: a click on an accordion mark in the build panel can be ignored for four reasons with `effects 0`.
- Undiagnosable bug: "the accordion toggle in build mode does nothing".
- Proposed line: `#<n> note setAccordion refused: <notBuilding|notBuildDisplay <key>|noWorkspace|zoneNotInLayout zone <z>>`; on success `#<n> note setAccordion workspace <id> zone <z> <old|none> -> <new|none>`. `.notice`.
- Who logs: Engine via a returned reason or the trace.
- Day file: yes. Volume: per click.
- Priority: P1.

#### core-arrangements-membership-misc-17
- file:line: BuildMode.swift:77 (`chooseTemplate`: display is not the build display or shows nothing -> `[]`), L98-100 (`applyTemplate`: template has no zones, show all while a display shows the workspace, workspace unknown -> `[]`), L106 (workspace hidden: layout stored, no effect, restore deferred to the next switch), L116-118 (a window skipped: left alone, or parked).
- symbol: `chooseTemplate`, `applyTemplate`.
- Silent today: `koko template` / panel picker either changed the layout, changed it without moving windows (hidden), or did nothing; `effects 0` for all three. Left-alone and parked windows silently keep their old frame.
- Undiagnosable bug: "template applied but windows did not move" (workspace hidden? windows left alone? show all on?).
- Proposed line: `#<n> note applyTemplate workspace <id> zones <z> remapped <m> restored <r> skippedLeftAlone <a> skippedParked <p> <shownOn display <key>|hidden>`; `#<n> note applyTemplate refused: <noZones|showAll|unknownWorkspace|notBuildDisplay>`. `.notice`.
- Who logs: Engine from `[Effect]` + a returned counts struct (`restores.count` is already in the effects count, the rest is not).
- Day file: yes. Volume: per template apply.
- Priority: P1.

#### core-arrangements-membership-misc-18
- file:line: BuildMode.swift:46 (`guard isLaunched`), L51 (`setBuildMode(true)`: already building, or no target display -> `[]`), L47-49 (leaving: `endBuildMode` also closes the name prompt, keeps the new workspace), L55-56 (entering from show all ends it).
- symbol: `setBuildMode(_:)`, `endBuildMode()`.
- Silent today: ⌃⌥⌘M while building keeps the build display and returns nothing; before launch it is dropped. Which display became the build display is only in `desk`.
- Undiagnosable bug: "build mode did not open" / "opened on the wrong display".
- Proposed line: `#<n> note buildMode <entered display <key>|alreadyBuilding display <key>|left promptClosed <true|false>|refused: noTargetDisplay|notLaunched>`. `.notice`.
- Who logs: Engine diff of `desk.view`, `desk.buildDisplay`, `namePrompt` (no core change).
- Day file: yes. Volume: per user action.
- Priority: P1.

#### core-arrangements-membership-misc-19
- file:line: BuildMode.swift:130-135 (`rename`: blank name or unknown workspace ignored, prompt closed anyway), L61 `finishBuildModeFirst` announce, ShowAll.swift:12-13 (`showAll` before launch dropped; refused while building with the announce), L24 (`endShowAll` outside show all).
- symbol: `rename(_:to:)`, `showAll()`, `endShowAll()`.
- Silent today: a rename to blank keeps the old name with no trace (the name prompt closes as confirmed). Show all refused while building is HUD-only.
- Undiagnosable bug: "I renamed the workspace and the name did not change" (blank/whitespace, or id gone), "show all hotkey does nothing" (building).
- Proposed line: `#<n> note rename workspace <id> <applied length <n>|refused: blank|unknownWorkspace>`; `#<n> note showAll refused: building`; `#<n> note showAll <on restored <n> parked windows|off reasserted>`. `.notice`.
- Who logs: Engine diff of `workspaces[].name`, `desk.view`, and the restore count from effects (`effects` already counts restores for showAll).
- Day file: yes. Volume: per user action.
- Priority: P1.

### P2

#### core-arrangements-membership-misc-20
- file:line: Membership.swift:25-33 (`joinWorkspace(at:...)`: new window key minted, tracked, fingerprint, `restoreBursts.join`), L66-69 (`admit`: new member id, free placement at the candidate frame), IDCounters.swift:21-24 (`mintWindowKey`).
- symbol: `joinWorkspace(at:on:_:of:reusing:)`, `admit`.
- Silent today: which workspace a new window joined, with which key and member id, on which display, and why (opened where it was / app rule / seat / fills a waiting place), is not logged. The mapping window key -> pid/windowID/workspace appears nowhere.
- Undiagnosable bug: "window 41 disappeared when I switched - which workspace had it?" The binding (pid, CG window id) -> koko key link is never recorded either.
- Proposed line: `#<n> note window <key> joined workspace <id> member <id> display <displayKey> pid <pid> cgWindow <id> via <opened|rule|seat|fill|giveBack>`. `.info` in the unified log; `.notice` for the day file is justified because it is the only identity record (one per new window).
- Who logs: Engine diff of `state.windows` keys before/after plus `state.owner(of:)` for the new keys (no core change); the `via` reason needs the trace.
- Day file: yes. Volume: per new window (rare).
- Priority: P2.

#### core-arrangements-membership-misc-21
- file:line: Membership.swift:153-163 (`forgetWindow`), L44-58 (`moveWindow` clears the old member, focus history, `lastFocused`), L99 (`moveMember` clears `lastFocused`).
- symbol: `forgetWindow(_:)`.
- Silent today: a window leaves the desk, with its placements in every variant, its focus-history entries and `lastFocused`, and nothing says so. When the app has a bundle id a waiting place is left instead (other slice), but even that is unlogged here.
- Undiagnosable bug: "window disappeared from koko" - gone because the app quit, or forgotten as a tab swap/duplicate?
- Proposed line: `#<n> note window <key> forgotten member <id> workspace <id> placementsCleared <n> wasLastFocused <bool>`. `.notice`.
- Who logs: Engine diff of `windows.keys` removed (before - after), with the owner from `before`.
- Day file: yes. Volume: per closed window.
- Priority: P2.

#### core-arrangements-membership-misc-22
- file:line: Arrangement.swift:69-98 (`replaceZones`: placement or remembered placement whose old zone id is not in the old layout, or no overlap, is kept pointing at a zone that no longer exists, L76-77 guard; seats of zones with no overlapping new zone are dropped, L93; seat lists merge, L94; zone ids minted L73), BuildMode.swift:104.
- symbol: `Arrangement.replaceZones`.
- Silent today: members that did not remap and now point at a removed zone id, merged seat lists, dropped seats. Only the moved members are returned (and used for restores).
- Undiagnosable bug: "after applying a template my window has no zone and is not restored" (stale zone id) and "my app seat disappeared".
- Proposed line: `#<n> note replaceZones workspace <id> oldZones <o> newZones <n> membersRemapped <m> membersLeftStale <s> rememberedRemapped <r> seatsMerged <x> seatsDropped <d> newZoneIds <first>..<last>`. `.info`; `.notice` when s or d > 0.
- Who logs: Engine; `replaceZones` returns a small report next to `moved` (it is `@discardableResult` today).
- Day file: only when stale/dropped > 0. Volume: per template apply.
- Priority: P2.

#### core-arrangements-membership-misc-23
- file:line: Workspace.swift:102-117 (`recall`: a remembered zone placement whose zone no longer exists is dropped, L109-113; others restored), L87-95 (`remember`), L75-82 (`forgetPlacements`), used by Membership.swift:48, L57, L96-101, L158.
- symbol: `Workspace.recall(_:)`, `remember`, `forgetPlacements`.
- Silent today: a window returning to a workspace after a crossing/send/gather gets its remembered placements back, except the ones whose zone is gone; the dropped placement makes the variant place it "as one it does not place yet" (zone seat or free), a different outcome that is not logged.
- Undiagnosable bug: "I sent the window back and it lost its zone".
- Proposed line: `#<n> note member <id> recalled in workspace <id> placementsRestored <r> droppedZoneGone <d>`; `.info`, `.notice` when d > 0.
- Who logs: Engine, via a count returned by `recall` (`@discardableResult`) accumulated in the trace.
- Day file: when d > 0. Volume: per send/crossing/gather.
- Priority: P2.

#### core-arrangements-membership-misc-24
- file:line: Reorder.swift:41-58 (`renumberWorkspace`: swap with the holder of the number, default names rewritten (`renumber` L62-68, `isDefaultName` L72-76), `appRules` and `displayProfiles` renumbered L49-50, resort L51-52), Engine side `renumberRuleSettings`.
- symbol: `renumberWorkspace`, `renumber`.
- Silent today: the outcome (which workspace swapped, which was left with no number, which names changed, how many rules and preferred displays moved) is only in the HUD text, private. App rules and preferred displays change silently with a reorder.
- Undiagnosable bug: "after reorder, Slack's rule points at the wrong workspace" (rules renumbered by number).
- Proposed line: `#<n> note renumber workspace <id> <old|none> -> <new> other <id|none> -> <old|none> renamedDefaults <k> appRulesChanged <r> preferredDisplaysChanged <p>`. `.notice`.
- Who logs: Engine diff of `workspaces[].number/name` plus `appRules`/`displayProfiles` before/after.
- Day file: yes. Volume: per reorder.
- Priority: P2.

#### core-arrangements-membership-misc-25
- file:line: Accordion.swift:87-141 (`relayoutAccordions`: skipped while `isDeskReassertPending` L90; admitted-window frame fix L93-111 with skips at L97-107; held window excluded L96/L117; windows not shown skipped L124; restores inserted L134-139), L54-67 (`accordionLayouts` skips displays with no layout), L25-34 (`accordionStack`: left-alone or untracked windows excluded).
- symbol: `relayoutAccordions(since:effects:admitted:)`, `accordionStack`, `zoneFrame`.
- Silent today: after every event the pass may add restores for accordion stacks; the `effects N` count includes them but not which. A pass skipped because a re-assert is pending, or a window excluded because it is left alone, is invisible.
- Undiagnosable bug: "accordion stack of 3 windows shows 2 edges" (a window left alone / untracked excluded from the stack), "accordion did not re-lay out after a window opened" (pass skipped by pending re-assert).
- Proposed line: `#<n> note accordion workspace <id> zone <z> display <key> stack <k> direction <dir> restored <r>`; `#<n> note accordion skipped: deskReassertPending`. `.info`; the day file should get the first only when r > 0 and at most one line per zone per event (`.notice`).
- Who logs: Engine; `relayoutAccordions` returns the per-zone `(key, stack count, restored count)` through the trace. Never per frame; it runs per event only.
- Day file: when r > 0. Volume: per event with accordion changes (low, bursts on window open/close).
- Priority: P2.

#### core-arrangements-membership-misc-26
- file:line: AppRules.swift:30-48 (`appRulesFromDesk`: windows not tracked skipped L34, unnumbered workspace (nil) L35/L42, an app in several workspaces L42 `numbers.count == 1`, empty bundle id L33, a place alone gives no rule L38).
- symbol: `appRulesFromDesk(mergedInto:)`.
- Silent today: a save writes rules for some apps and not others; the dropped apps (ambiguous, unnumbered, no window) leave no trace. CommandResolver reports only "App rules: N from the desk".
- Undiagnosable bug: "I saved the arrangement but app X got no rule".
- Proposed line, at the platform caller (`arrangementReply` / `CommandResolver.ruleChange`): `rules fromDesk <n> added <a> updated <u> kept <k> skippedAmbiguous <m> skippedUnnumbered <x>`. `.notice`, category `events`.
- Who logs: Engine (diff of settings rules before/after `takeRuleSettings`); skipped counts need the function to return them.
- Day file: yes. Volume: per arrangement save.
- Priority: P2.

#### core-arrangements-membership-misc-27
- file:line: SavedArrangements.swift:35-52 (`saveArrangement`: `shown[slot]` missing for a display that shows no workspace L37; `?? Arrangement(...)` empty arrangement for the configuration L40; waiting places without a remembered placement saved without a placement L41-45; the previous save for the combination replaced L50; timestamp floored L52).
- symbol: `saveArrangement(at:)`.
- Silent today: what exactly was saved (counts per workspace, places without placement, replaced vs new).
- Undiagnosable bug: "a window did not come back to its zone after apply" - was its place saved with a placement?
- Proposed line: `#<n> note saveArrangement workspaces <w> placements <p> placesWithoutPlacement <x> slots <s> emptyArrangementWorkspaces <e> replaced <bool>`. `.notice`.
- Who logs: Engine diff of `savedArrangements` (counts computed from the stored value).
- Day file: yes. Volume: per save.
- Priority: P2.

#### core-arrangements-membership-misc-28
- file:line: ShowAll.swift:11-16, L23-27, L35-43 (`restoreEveryParkedWindow`: windows restored count; left-alone included), Handle.swift `announcesShowAllEnded`.
- symbol: `showAll`, `endShowAll`, `restoreEveryParkedWindow`.
- Silent today: the `processed` line has `effects N` (the restore count) and no `shown` change; whether show all ended because of a hotkey, a switch or build mode is only the private HUD text "Show all ended".
- Undiagnosable bug: "windows stayed visible after show all" (which event ended show all).
- Proposed line: `#<n> note showAll on restoredWindows <n> leftAlone <a>` / `showAll off by <event kind> reassert displays <d>`. `.notice`.
- Who logs: Engine diff of `desk.view` before/after plus the event kind.
- Day file: yes. Volume: per user action.
- Priority: P2.

#### core-arrangements-membership-misc-29
- file:line: Frame.swift:29-33 (`insetTop`: negative inset clamped to 0, an inset taller than the frame leaves a zero-height frame), L41-44 (`movedBelowTop`: returns the frame unchanged when `area.height <= 0`).
- symbol: `Frame.insetTop(by:)`, `Frame.movedBelowTop(of:)`.
- Silent today: clamps and no-ops are not reported; windows may stay under the bar when the inset exceeds the display's visible height.
- Undiagnosable bug: "windows are under the status bar on the small display".
- Proposed line: at the platform caller that computes the bar inset (category `bar-snapshot`, other slice): `bar inset <v> clamped: <negative|tallerThanDisplay <displayKey> height <h>>`. `.notice`, once per change of inset. No private part.
- Who logs: platform service that reads the bar inset, not the core.
- Day file: category `bar-snapshot` is not persisted: route through EventLog or add a public `events` line.
- Volume: rare.
- Priority: P2.

#### core-arrangements-membership-misc-30
- file:line: Workspace.swift:26-56 (decode synthesized: a variants array that is empty or an `activeVariant` out of range traps in the `arrangements` getter/setter at L54-55), Arrangement.swift:34-41 (`remembered` falls back to `[:]`; other keys required), MemberID.swift:13-15 / WorkspaceID.swift / BundleID.swift (a non-integer dictionary key makes `init?(codingKey:)` return nil and the whole decode throw), IDCounters.swift (counters decode as a unit).
- symbol: Codable of `Workspace`, `Arrangement`, ids.
- Silent today: a damaged state.json that is structurally valid but has `activeVariant` out of range crashes on first access; the core invariant 11 (Invariant.swift:32) is checked in WorkspaceState+Invariants.swift:138 but nothing outside tests calls it (grep found no caller in Sources besides the file itself). The pre-ADR-0015 `remembered` fallback is silent (the owner's files "reset freely", so low value).
- Undiagnosable bug: "koko crashes at launch after a state.json edit" - crash with no earlier log line.
- Proposed line: at the runtime-state load (other slice), after a successful decode: `state.json loaded workspaces <n> windows <n> invariantViolations <k> [<invariant numbers>]` (`.notice`; `.error` with the number when k > 0), by running `WorkspaceState+Invariants` once on the decoded value. For the throw path, make sure the platform logs the `DecodingError` coding path (public: key path, never values).
- Who logs: platform runtime-state store.
- Day file: category `runtime-state` is not persisted: needs EventLog.
- Volume: once per launch.
- Priority: P2.

#### core-arrangements-membership-misc-31
- file:line: BuildMode.swift:9-34 (`activeZonesOnBuildDisplay`, `activeZones(on:)`, `activeAccordions(on:)`: nil / empty when outside build mode, no workspace or no layout), used by `koko save` and the panel.
- symbol: same.
- Silent today: `koko save` on a display with no layout gets nil; whether the refusal is "no layout" or "no workspace" is not in a log.
- Proposed line: at the command caller (Engine+Templates / Engine+Command, other slice): `save template refused: <noWorkspace|noLayout> display <key>`. `.notice`.
- Who logs: Engine (the resolver already knows).
- Day file: yes. Volume: per command.
- Priority: P2.

### P3

#### core-arrangements-membership-misc-32
- file:line: SavedArrangements.swift:165-166 (`Dictionary(uniquingKeysWith: { first, _ in first })` resolves duplicate slots silently), WorkspaceState.swift:190 (same pattern in `slotKeys`).
- Silent: two displays with the same slot (or two saved displays on one slot) resolve to the first by dictionary order.
- Proposed line: `#<n> note arrangement duplicateSlot <slotKey> displays <k>`. `.info`. Engine from the trace.
- Day file: no. Volume: rare.
- Priority: P3.

#### core-arrangements-membership-misc-33
- file:line: Arrangement.swift:45-56 (`seat` moves an app out of another zone: "last seat wins"), AppRules.swift:11 (`appRules.first(where:)`: duplicate rules for an app, the first wins), L9 and L33 (apps with an empty bundle id are never ruled or counted).
- Silent: a seat move from zone A to zone B, duplicate rules, and empty bundle ids are decided without trace.
- Proposed line: `#<n> note seat app moved from zone <a> to zone <b> workspace <id>` (`.info`); `#<n> note appRule duplicate rules <k> first wins` (`.info`); the empty bundle id is covered by gap 08/10 through `via`.
- Who logs: Engine via the trace. Day file: no. Volume: rare.
- Priority: P3.

#### core-arrangements-membership-misc-34
- file:line: Accordion.swift:25-34, L41-49 (`zoneFrame` returns the full zone when `key` is not in the stack), L96-107, L117, L124 (`continue`s of the accordion pass).
- Silent: per-window reasons the pass left a window alone (held by a drag, not shown, restore already in effects, target equals the frame).
- Proposed line: `#<n> note accordion window <key> skipped: <held|notShown|alreadyRestored|sameFrame>` at `.debug` only (per event, per window of a stack).
- Who logs: Engine trace, `.debug` only. Day file: no. Volume: per event, per stack window.
- Priority: P3.

#### core-arrangements-membership-misc-35
- file:line: Membership.swift:29 (`title` empty becomes nil fingerprint title), L32 (`restoreBursts.join` only when `member == nil`), IDCounters.swift (minting), Workspace.swift:134-138 (`nextVariantName`), L123-130 (`refusal(forVariantName:)` blank or taken: the caller in Variants decides to announce).
- Silent: title normalisation, counters at launch (`launch resets the counters`), name refusals.
- Proposed line: at launch, `#<n> note counters workspace <a> member <b> windowKey <c> zone <d>` (`.info`); variant name refusals are covered by the Variants slice.
- Who logs: Engine. Day file: no. Volume: once per launch.
- Priority: P3.

#### core-arrangements-membership-misc-36
- file:line: DragState.swift (all), ReorderDirection.swift, Member.swift, IdentifierCodingKey.swift: pure value types, no decision. Drag transitions are decided in the pointer rule (other slice).
- Priority: none (listed so the slice is accounted for).

## 4. Cross-cutting notes for the lead

1. The core has two kinds of silence. (a) Guards that return `[]` with no reason (cycle, reorder, accordion, template, build mode, rename, save/remove/apply, `cross`, `moveMember`, `joinWorkspace`). (b) Choices that return the same shape with different internals (restore per display, rule target display, profile chosen, crossing outcome). The Engine's `effects N` cannot tell either apart.
2. A transient decision trace fits the existing design. Add `package private(set) var notes: [DecisionNote]` to `WorkspaceState` (not in `CodingKeys`, like `drag`), reset at the top of `handle`, appended by rules. `DecisionNote` is an `Equatable, Sendable` enum of reason codes with ids and counts only (no names, frames, bundle ids). The Engine writes `state.notes` after the `processed` line. Keep it out of `==` (or tests that compare states will break). The pure-core ADR (0002) is untouched: no I/O, deterministic.
3. Cheaper for many P1s: no core change. The Engine already holds `before` and `state`; it can diff `savedArrangements`, `activeProfile`, `accordionPadding`, `desk.view`, `desk.buildDisplay`, `workspaces[].number/name`, `windows.keys` and the owner map, and write one `note` line each. This covers gaps 06, 15, 18, 19, 20, 21, 24, 27, 28 outright. Rules that refuse need the reason, so those get a returned enum (gaps 01-05, 07-09, 11, 13, 14, 16, 17).
4. `Effect.announce` text is the only record of many refusals and is private. Make those strings stable codes: give `Effect.announce` an optional `reason: AnnounceReason` (or have the Engine classify the fixed strings "Already last", "Already first", "Finish build mode first (⌃⌥⌘M)", "Show all ended", "no saved arrangement") and log a separate public line `announce reason <code>`. Do not glue it to `announce on <screen>`: the e2e regex would put it in the screen name.
5. New lines must not end in `effects <n>` and must not start with `hotkey `/`url `/`announce on `/`dropped park of window `; `#<n> note ...` is parsed as `other` by e2e/src/oracles/events.ts (checked) and does not change an existing format.
6. Day-file reach: `note` lines only reach the files through `EventLog` (category `events`). Notes should use `.notice` for decisions a user could report as a bug, `.info` for state counts, `.debug` for per-window skip reasons. Nothing in this slice runs per frame or per mouse move, so there is no volume hazard beyond the per-event accordion pass (log only when it restored something).
7. `Engine+Command.swift` and `Engine+Settings.swift` have no log call: a refused `koko arrangement`, `koko renumber` or Settings-window change is never written. One line per `CommandReply` (`command <name> <ok|refused code>`) in the `socket` or `events` category would cover every first-line refusal in this slice for the CLI path. This is the highest-leverage single change; it is outside this slice.
8. Decode paths: `WorkspaceState.init(from:)` (WorkspaceState.swift ~L231-258) drops a waiting place that does not decode (`LenientPlace`, `try?`) and defaults `savedArrangements`/`waitingPlaces`; `Arrangement` defaults `remembered`. These are silent fallbacks in the file loader's domain; the platform loader should log what it dropped (needs the decoder to report counts). Invariants (`WorkspaceState+Invariants.swift`) have no caller in Sources: running them once after load, and after each event in debug builds, would log any repair or break (`.error`, invariant number).
9. All proposed public parts use only ids, numbers, display keys, slot indexes, profile indexes and reason codes (SW-28). Private parts (names, bundle ids, combination title, profile names) are listed per gap.
