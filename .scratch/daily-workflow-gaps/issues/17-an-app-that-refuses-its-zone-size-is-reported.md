# 17: An app that refuses its zone size is reported

**What to build:** Found in the aeroespace-space hand test on the owner's Mac (2026-11-23, `.scratch/aeroespace-fork/hand-test.md`, finding 1). Some apps have a minimum size: GitHub Desktop needs 960 pt wide, KokoBrain 800 pt and Claude 600 pt. When koko puts such a window in a smaller zone, the app keeps its own size and the window runs past the zone. koko says nothing. Workspace 2's 50/50 fits on the AW2724HF (960 pt per half). After a ⌃⌥⌘→ swap onto the MacBook (735 pt per half), GitHub Desktop spilled 225 pt past the right screen edge. Claude stuck out 14 pt past a 586 pt zone. DaisyDisk, put in a 735 × 803 zone, kept 838 × 302. No move loop happened. This is the confirmed gap g-delta-15 in the aeroespace-fork spec ("Tell the user when a seat or apply fails"). It is probably why the owner's preset used 51.6%.

With this Issue, under the recommended defaults (Owner questions in Notes), koko shows a HUD when a zoned window answers koko's restore larger than the frame koko asked for. The text names the app and both sizes, for example "GitHub Desktop doesn't fit its zone: 960 × 803 pt in 735 × 803". koko leaves the window where its app put it and sends no second move. The placement stays the zone, so the next restore asks for the zone again. Each restore of the window can give one report. Several windows in one observation give one HUD message, one line each. Free windows are never reported. No state is added: `state.json` and `settings.json` do not change.

**Files:** Sources/KokoCore/Events/ObservedApp.swift, Sources/KokoCore/Events/Effect.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift, Tests/KokoCoreTests/ZoneSizeReportTests.swift, Tests/KokoCoreTests/Support/Fixtures.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/Support/FakeWindowSystem.swift, Tests/KokoPlatformTests/EngineHotkeyTests.swift, docs/spec/zones-drag-and-snap.md, docs/spec/zone-resize.md, docs/spec/parking-and-rescue.md, docs/spec/send-and-hotkeys.md, docs/spec/displays.md, docs/spec/README.md, GLOSSARY.md

**Blocked by:** 16

**Status:** ready-for-agent

**Notes:**

- Line numbers are from main at b42b814 (the aeroespace-fork spec as it was at b42b814). Find the code by the names given if it moved.
- Blocked by 16 because both change the same lines. Issue 16 (in progress, branch `issue/16-koko-keeps-the-frame-an-app-settles-on-after-a-restore`) replaces `isAnswerToKoko` with `let answered = window.unansweredRestore` in `refresh` (`WorkspaceState+Observed.swift:445-459`). That is the comparison this Issue needs. Build on Issue 16's merged version, and on its rule for when an answer has "settled".

What koko does today (KokoCore):
- A restore of a zoned window computes the zone frame from the display's visible frame only (`zoneFrame`, `Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift:42-50`; `ZoneGeometry.frame`, `Sources/KokoCore/Zones/ZoneGeometry.swift:10-18`). Nothing about a minimum size enters it. The switch sets `.shown(frame:)` before macOS answers and emits the restore (`WorkspaceState+Switch.swift:200-202`). The zone hotkey and drops do the same through `snap` (`WorkspaceState+Zone.swift:33-51`).
- `handle` records every restore's frame as `TrackedWindow.unansweredRestore` (`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:30-32`; the field at `Sources/KokoCore/Workspace/TrackedWindow.swift:32-39`).
- The next observation of the window, once koko is not moving it, is the answer. `refresh` clears the field (`WorkspaceState+Observed.swift:445-446`) and adopts the frame macOS reports while the centre is on the window's display (`:447-448`). The frame koko asked for and the frame the app kept are both in hand there. Nothing compares them.
- No loop follows. The answer is not passed to `followMove` (`:454-459`), and `followMove` changes free placements only (`:487-494`). The only restore an observation sends for a shown window is `keepBelowBar` (`:318-340`), which only moves windows over the bar band. A frame that spills past the right edge keeps its centre on the display, so neither a crossing nor a rescue runs. This matches the DaisyDisk row of the hand test.
- `docs/spec/zones-drag-and-snap.md:252` lists this as an open point: "What the user sees was not checked."

What koko does not do today:
- No log line either. A failed move is logged only when an Accessibility call throws (`Sources/KokoPlatform/Engine/EffectDispatcher.swift:203-218`; `docs/spec/parking-and-rescue.md:91`). An app keeping its minimum size answers the size write with success, so nothing is logged (a researcher found no "effect not carried out" line in the `effects` log for the hand test, 10:10–10:45). Not proven on the Mac which AX call returns what.
- The platform reads no minimum size. No `AXMinimum…` attribute is read in `Sources/KokoPlatform`, and `WindowCandidate` has only `frame`. A minimum can only be inferred from answers.
- `WindowSystem.restore` returns `Void` (`Sources/KokoPlatform/WindowSystem/WindowSystem.swift:29`). The restore reads the window's frame before the plan, to choose the step order (Issue 15, `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:41-50`), not after it. Only parks are read back (`.parkLanded`, `EffectDispatcher.swift:192-193`).

The change (KokoCore):
- `refresh` (`WorkspaceState+Observed.swift:423-478`), at the answer, with the centre on the window's own display: the window does not fit its zone when all of these hold:
  - the member's placement in the current configuration is `.zone`;
  - the desk is not in show all (show all restores parked windows to their last frames, not to zones, `WorkspaceState+ShowAll.swift:18-27`);
  - the window is not left alone, and the displays are settled;
  - the answered width is more than the asked width plus 4 pt, or the answered height is more than the asked height plus 4 pt.
  Name the tolerance (for example `zoneFitTolerance = 4`, next to `parkPointTolerance` at `:498`).
- Compare with the frame koko asked for (`unansweredRestore`), not with the zone's rectangle. An accordion zone lays its windows out offset and narrower (`ZoneGeometry.accordionFrame`), and the asked frame already holds that.
- The window's state is handled exactly as today: it is shown at the answered frame, its placement stays the zone, and no restore is sent.
- `Refresh` (`:379-387`) gains a case for this, for example `.doesNotFit(asked: Frame)`, which `decide`'s `record` (`:130-136`) treats as `.stays` and also collects with the app's name. The loop at `:137-155` has the `ObservedApp` at hand. The tab-swap refresh in `apply` (`:234-244`) treats it as `.stays` and reports nothing.
- `Decision` (`:42-69`) carries the collected windows. `observe` (`:32-38`) returns `apply(...)` followed by one `.announce(text)` when any window does not fit.
- The text: one line per window, in window-key order, identical lines once, joined by a newline. Each line is "<app> doesn't fit its zone: <W> × <H> pt in <w> × <h>", with the answered size first and the asked size second, rounded to whole points. The HUD replaces the text on screen with each new message (`Sources/KokoPlatform/HUD/LiveHUD.swift:27-38`), so one combined message per batch is needed. The HUD view wraps multi-line text (`LiveHUD.swift`, `HUDView`).
- The app's name: `ObservedApp` (`Sources/KokoCore/Events/ObservedApp.swift:2-23`) gains `name: String?`, with a default of nil in `init`, so the existing call sites compile. With no name, the bundle id stands in (`Fingerprint.app`, `Sources/KokoCore/Workspace/Fingerprint.swift:4`).
- `Effect`'s doc comment says "An announcement stands alone" (`Sources/KokoCore/Events/Effect.swift:5-6`). Reword it: an observation's batch can end with the size report. The dispatcher shows an announcement at once, on no lane, wherever it sits in the batch (`EffectDispatcher.swift:114-117`, `:154-157`). The `.observed` case in `handle` appends `rescue`'s effects after it (`WorkspaceState+Handle.swift:45-56`), which is harmless for the same reason.
- No new invariant. Placements, seats and memberships do not change, so invariants 3, 6, 11 and 12 are untouched.

The change (KokoPlatform):
- `LiveWindowSystem` builds each `ObservedApp` (`Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:49-56`). Pass `name: app.localizedName`, the name the bar and `koko state` use (`Sources/KokoPlatform/Apps/AppDisplayName.swift:8-13`).
- Nothing else. The `.announce` from an observation already reaches the HUD: `dispatchReparks` enqueues every effect that is not a re-park (`EffectDispatcher.swift:114-117`).

Owner questions (each with the recommended default, which "What to build" follows):
1. **What koko does when a zoned window comes back larger than its zone.**
   - A, report only, and leave the window where its app put it. **Recommended.** It is the cheapest option and a pure core test on data koko already has. It keeps "the move itself is not retried" (`docs/spec/parking-and-rescue.md:91`) and Issue 16's "koko restores once per restore event".
   - B, report and keep the window inside the display. One more restore shifts it left or up by the overflow, with a guard against fighting the app, like `barMovedFrom` (`TrackedWindow.swift:25-31`). Nothing spills off screen, but the window then covers its neighbour. On the MacBook, GitHub Desktop would cover 225 pt of Herdr's half. It is a second move per answer, and the platform half needs a hand check.
   - C, give the zone more room by shrinking its neighbours. It needs per-app minimum sizes learned and remembered, and a change to `zoneFrame` that the overlay and hit tests also follow (`Drag/WorkspaceState+Pointer.swift:189`). It rewrites the owner's divider sizes, which belong to the variant (Issue 01). On the MacBook, GitHub Desktop needs 960 / 1470 = 65.3% of the width. Costliest, and hardest to test.
   B and C can each be their own Issue later.
2. **Where it is shown.**
   - The HUD only, one combined message per batch. **Recommended.** It reuses `.announce` and adds no state.
   - The HUD and a disabled status-menu row ("GitHub Desktop doesn't fit zone 2") until the layout or the displays change. It follows the "is unavailable" row (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift:75`). It needs remembered refusals and a rule for clearing them.
   - The HUD and a build-mode marker on a zone smaller than a seated app's known minimum (`ZoneOverlayModel.labels`, `Sources/KokoCore/Drag/ZoneOverlayModel.swift:55-62`; `BuildModePanelModel.ZoneRow`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:8-14`). It needs per-app minimums learned from past refusals and saved (a schema bump, allowed by the owner's no-compatibility rule, `.scratch/daily-workflow-gaps/spec.md:22`). This is the aeroespace-space editor's "Live warnings (minimum width)" screen (`.scratch/aeroespace-fork/spec.md:107`).
3. **How often.**
   - On every answer to a restore of a zoned window: a snap, ⌃⌥⌘F1–F9, ⌃⌥⌘L, ⌃⌥⌘→/←, a switch, a seated newcomer, a divider move. **Recommended.** It needs no state and is easy to test. The downside: every swap onto the MacBook repeats "GitHub Desktop doesn't fit its zone".
   - Once per app, zone and display until the layout or the displays change. It is quieter but needs remembered state.
4. **What counts.**
   - Larger than the asked frame by more than 4 pt on either side, zoned windows only. **Recommended.** 4 pt is aeroespace-space's tolerance. Claude's 14 pt passes it. A window smaller than its zone harms nothing, so it is not reported. DaisyDisk is still reported, because it is wider than its zone.
   - Any size difference over 4 pt, smaller too. DaisyDisk's 302 pt height in an 803 pt zone would count alone.
   - Width only.
5. **The text.**
   - "GitHub Desktop doesn't fit its zone: 960 × 803 pt in 735 × 803". **Recommended.** It names the app and shows both sizes, which covers width, height and both.
   - "GitHub Desktop needs 960 pt, its zone has 735" (aeroespace-space's shape). Shorter, but it reads wrong for a window that is too tall, or one that is larger than its minimum.
   - "Zone 2 is too small for GitHub Desktop". It has no sizes.

Context for the owner, not a question for this Issue:
- A workspace has one zone layout per display configuration, and whichever display shows it resolves the zones in its own visible frame (`docs/spec/zones-drag-and-snap.md:213`). So with both displays connected, workspace 2's split is the same on the AW2724HF and on the MacBook. 51.6% gives about 991 pt on the AW and about 758 pt on the MacBook. No near-even split fits GitHub Desktop on the MacBook. A drag cannot hold 51.6% anyway: the magnet snaps within 0.02 of 1/2 (hand test #11). A split per display would be its own Issue.
- `.scratch/zone-resize/spec.md:35` decided "not handled … Rare, visible and recovered by a switch". The hand test shows it is not rare and not recovered by a switch: each swap onto the MacBook brings the spill back. This Issue adds the report only. It still adds no reconciliation.

Defaults taken (small points the questions leave open):
- Default taken: only zoned placements are checked. A free window keeps the frame its app settles on (Issue 16), so it cannot refuse anything.
- Default taken: nothing is reported during show all, for a window left alone, or with the displays not settled. A display change's re-assert is answered in a later, settled observation, and that answer is checked.
- Default taken: nothing is reported in a relaunch's own observation, whose effects are dropped (`WorkspaceState+Relaunch.swift:81`). The relaunch's later restores are answered in normal observations and are checked.
- Default taken: an answer whose centre is on another display crosses there, as today, and is not checked.
- Default taken: a window seen again at the same frame is not reported again, because the answer is consumed once (`WorkspaceState+Observed.swift:446`).
- Default taken: the HUD shows on the display under the pointer, like every HUD message (`docs/spec/displays.md:289`), not on the window's display.
- Default taken: no log line is added. The HUD is the report.

Risk to check on the Mac: whether the first scan after the restore already shows the app's clamped size. If an Electron app (GitHub Desktop, Claude) first answers at koko's frame and widens a moment later, the answer looks exact and the report is missed. Issue 16 has the same unknown and decides when an answer has settled. Follow its rule. If the manual check shows a missed report, record the observation stream in Comments before changing the rule.

Changes to existing tests (none is weakened):
- None expected. No existing core test answers a zoned window's restore larger than asked: `OtherAppMovesTests."a zoned window another app moved comes back to its zone after a switch away and back"` (`Tests/KokoCoreTests/OtherAppMovesTests.swift:190-203`) answers at the zone frame first and moves the window later, and `RandomEvents.apply` carries every restore out exactly (`Tests/KokoCoreTests/Support/RandomEvents.swift:389-394`). If a test that compares whole effect lists breaks, list it in the review with the reason.
- `RandomSequenceTests` ignores `.announce` in its effect count (`Tests/KokoCoreTests/RandomSequenceTests.swift:130-135`). Its `switchToNumber` count treats an announce as a missing number (`:188-193`). The new announce comes from `.observed` batches only, so that count is not affected.

If the build gets too big: it should not. It is one core check, one text, one platform field and their tests. Keep it one Issue.

Multiple displays: the check runs on whichever display shows the window, against the frame koko asked for there. The same layout can fit on the AW2724HF and not on the MacBook. Status to record in the spec: core-tested on fixture A (a 960 pt window fits the AW's half and does not fit the MacBook's) and Engine-tested on the main display; arrangement B and the lid closed not tested; hand-checked on arrangement A in this Issue's manual check; three displays not tested.

- [ ] Test first (SW-20): `ZoneSizeReportTests."a zoned window that answers koko's restore wider than its zone shows its size on the HUD"`. Notes' window 21 (app name "Notes") is in the right-half zone of the fixture's main display (756 × 949). A switch restores it to (756, 33, 756, 949). The next observation shows it at (756, 33, 960, 949). That batch's last effect is `.announce("Notes doesn't fit its zone: 960 × 949 pt in 756 × 949")`, and it holds no other announcement. It fails before the change.
- [ ] Test first: `ZoneSizeReportTests."an answer taller than its zone, or wider and taller, shows its size too"` (`@Test(arguments:)`): (756, 33, 756, 1000) gives "… 756 × 1000 pt in 756 × 949"; (756, 33, 960, 1000) gives "… 960 × 1000 pt in 756 × 949".
- [ ] Test first: `ZoneSizeReportTests."the same frame seen again shows nothing more, and the next restore's answer shows it again"`. A second observation at (756, 33, 960, 949) has no `.announce`. A switch away and back restores the window to the zone's frame, (756, 33, 756, 949), and the answer at 960 again gives the announcement again.
- [ ] `ZoneSizeReportTests."a window that does not fit stays where its app put it: no second restore, and its placement stays the zone"`. The answer's batch has no `.restore` for the window, its visibility is `.shown(frame: (756, 33, 960, 949))`, and its placement is still `.zone(id:display:)`. This pins today's no-loop behaviour and passes before and after.
- [ ] Test first: `ZoneSizeReportTests."an answer at koko's frame, within 4 pt of it, or smaller than it shows nothing"` (`@Test(arguments:)`): (756, 33, 756, 949), (756, 33, 760, 953) and (756, 33, 600, 400) each give no `.announce`.
- [ ] Test first: `ZoneSizeReportTests."a free window that answers at another size shows nothing"`. Terminal's free window 11 is restored by a switch and answered 200 pt wider: no `.announce`.
- [ ] Test first: `ZoneSizeReportTests."an accordion window answered at its offset frame shows nothing, and one wider than that frame shows its size against it"`. In a horizontal accordion zone with two windows, an answer at the second window's offset frame gives nothing. An answer 100 pt wider gives a line whose second size is the offset frame's size, not the zone's.
- [ ] Test first: `ZoneSizeReportTests."two windows that do not fit in one observation give one announcement, a line each in window-key order"`. Exactly one `.announce` in the batch, whose text is the two lines joined by "\n".
- [ ] Test first: `ZoneSizeReportTests."with no app name the bundle id names the window"`. An `ObservedApp` with `name` nil gives "com.apple.Notes doesn't fit its zone: …".
- [ ] Test first: `ZoneSizeReportTests."nothing is shown while koko's restore is pending, for a window left alone, during show all, or with the displays not settled"`. Each case answers 960 wide and gives no `.announce`. The pending case is still reported by the next observation once `windowsBeingMoved` no longer holds the window.
- [ ] Test first: `ZoneSizeReportTests."on fixture A, a zoned workspace moved to the MacBook shows the window that does not fit its half there, and nothing back on the AW2724HF"`. On fixture A, workspace with Halves on the AW2724HF, a window of app "GitHub Desktop" in the left half, answered at (-242, -1050, 960, 1050): nothing. ⌃⌥⌘→ (`.moveShownWorkspace(.next)` with focus on the AW) restores it to (0, 33, 735, 857). The answer at (0, 33, 960, 857) gives `.announce("GitHub Desktop doesn't fit its zone: 960 × 857 pt in 735 × 857")`. ⌃⌥⌘← back to the AW and an exact answer give nothing.
- [ ] Test first: `EngineHotkeyTests."⌃⌥⌘F1 on a window whose app keeps a wider frame shows its name and size on the HUD after the next scan"`. `FakeWindowSystem` gains a per-window minimum width that `restore` clamps to (in `carryOut`'s change, `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:122-124`, `:184-191`). Terminal's window 11 (app name "Terminal", minimum width 960) is put in zone 1 of Halves. After the next scan, `FakeHUD.announcements == ["Terminal doesn't fit its zone: 960 × 949 pt in 756 × 949"]`. A further scan adds nothing. It fails before the change.
- [ ] `RandomEvents` gives one app a minimum width that its windows' restores are clamped to in `apply`. A `zoneSizeReports` counter in `RandomSequenceTests` (an `.observed` batch with an `.announce`) is > 0 for the three seeds. Every other guard counter stays > 0, and the invariants hold at every step.
- [ ] `docs/spec/zones-drag-and-snap.md`: the open point at `:252` becomes a behaviour section, "A window that does not fit its zone" (the rule, the text, what is not reported, no second move), with its multi-display status and its evidence (files and test names). Its Fixed values gain the 4 pt tolerance and the text. `docs/spec/zone-resize.md:151` (Not covered) says koko now reports the refusal on the HUD and still does not reconcile. `docs/spec/parking-and-rescue.md:155` (Not covered) says this one case is now shown on screen. `docs/spec/send-and-hotkeys.md` ("Putting the front window in a zone") links to the new section. `docs/spec/displays.md` says the check runs per display and the HUD shows under the pointer. `docs/spec/README.md:55` adds "koko says so on the HUD". `GLOSSARY.md` (HUD, `:303-305`) adds the text as an example.
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (agent on the owner's Mac, arrangement A: MacBook main with the AW2724HF above; owner's real apps; recorded in Comments). Back up `settings.json` first and restore it byte for byte at the end, as the hand test did, since ⌃⌥⌘F1–F9 record seats. Never close or quit Herdr or T3 Code. Quit only apps the check launched, close only windows it opened. (1) Workspace 2 (Herdr and GitHub Desktop, 50/50) on the AW: no HUD. ⌃⌥⌘→ onto the MacBook: the HUD shows "GitHub Desktop doesn't fit its zone: 960 × … pt in 735 × …" on the display under the pointer, and no line for Herdr. ⌃⌥⌘← back: no HUD. Three times. GitHub Desktop's frame stays the same for 5 s after each answer (no loop). (2) Claude put with ⌃⌥⌘F-n into a zone narrower than 600 pt: the HUD names Claude and 600. (3) DaisyDisk put in a 735 × 803 zone: the HUD names DaisyDisk and its 838 pt width. (4) Chrome put with ⌃⌥⌘F1 into a half it fits: no HUD. (5) A ⌃⌥⌘→/← round trip of a free window (T3 Code, moved, never closed): no HUD. Record whether the first scan after each restore already showed the app's size (the Risk in Notes). Then the existing `scripts/smoke.sh` suite passes.

## Comments
- 2026-11-23: drafted from .scratch/aeroespace-fork/hand-test.md (finding 1); open questions in Notes.
- 2026-11-23, owner's answers: the recommended default for every owner question in Notes, so "What to build" stands as written:
  1. A: report only; koko leaves the window where its app put it.
  2. The HUD only, one combined message per batch.
  3. On every answer to a restore of a zoned window.
  4. Larger than the asked frame by more than 4 pt on either side, zoned windows only.
  5. "GitHub Desktop doesn't fit its zone: 960 × 803 pt in 735 × 803".
  Status set to ready-for-agent.
