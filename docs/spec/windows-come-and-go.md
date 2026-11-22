# Windows that come and go

After the first launch, koko keeps each workspace's membership in step with the desk on its own: a window you open joins the workspace you are in, a window you close or whose app quits is dropped from its workspace, and windows that are minimized, hidden or in native fullscreen keep their workspace while koko leaves them alone. There is no "remember the app" today: when an app quits, koko forgets its windows, and when the app opens again its windows are treated as new ones. This file covers what happens between launches; the first launch and the eligibility rule are in [Eligibility and first launch](eligibility-and-first-launch.md), koko's own restart in [Persistence and recovery](persistence-and-recovery.md), and parking in [Parking and rescue](parking-and-rescue.md).

## Behaviors

### A window you open joins the active workspace where it opened

`core` · `tested` · `hand-checked`

When a new managed window appears with its centre on a display, it becomes a member of the workspace that display shows, with a free placement on that display at the frame macOS gave it; on the main display that is the active workspace. Windows on the other display join its workspace the same way (see [Displays](displays.md#windows-on-every-display-are-members-of-the-workspace-shown-there)). Nothing moves and nothing is focused by koko. It does not matter which app it is, whether it was open before in another workspace, or whether the app came to the front: it always joins the workspace that is active at that moment. In build mode that is the workspace being built; during show all it is the workspace show all returns to; while the name prompt is open it is the new workspace (a cancel then moves it to the previous one, see [Workspaces](workspaces.md)). The free placement stays the frame it joined at until a drag changes it, so a window an app later moves by itself returns to its join frame after a switch away and back (the test asserts the placement stays; the return itself follows from the switch, see [Zones, drag and snap](zones-drag-and-snap.md)). Windows of apps launched with `open -g` (Notes, Obsidian, Affinity, Chrome with a 4-window session and with one fresh window) were measured in koko's saved state as members of Workspace 1 between about 0.5 and 3.8 s after the launch on the owner's Mac (one display); those times include koko's state write, so they are upper bounds.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:107-125`, `:206-208`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:6-21`, `ObservedTests.a new managed main-display window joins the active workspace with a free placement at its frame and no effects`, `ObservedTests.a window moved on the main display stays a member, shown at its new frame, with its placement unchanged`, `ShowAllTests.a window opened during show all joins the active workspace, which show all returns to`, `NewWorkspaceTests.a window that joined the new workspace before the cancel becomes a shown member of the previous one`, `.scratch/mvp-01-hardening/issues/06-how-real-apps-open-in-the-background.md` (Comments, "koko joined" column)

### When koko notices a new or closed window

`core` · `tested`

koko re-reads the desk on these signals: an app's window created, destroyed, moved, resized, minimized or restored, or its focused or main window changing; an app launching, quitting, being activated, hidden or unhidden; the Mac waking; the displays changing; the screen locking; each mouse-up; and a check every 2 s that compares the set of CoreGraphics window ids with the last scan and asks for a scan only when it changed. A newer scan replaces one still running, and only the newer one counts. A window that has focus as it opens becomes its workspace's most recently focused member once the scan that tracks it lands.

Evidence: `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:45-67`, `:93-106`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:20-28`, `Sources/KokoPlatform/Pointer/PointerService.swift:84-90`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:17-35`, `:76-90`, `EngineObservingTests.a second scan request while one is in flight cancels the first, and only the newer observation reaches the core`, `EngineObservingTests.the window-id set check asks for a scan only when the set changed`, `EngineObservingTests.an activation asked with a scan reaches the core after the observation, even when a newer scan replaces it`

### New windows wait for the mouse button

`corner case` · `tested`

While the left mouse button is down, no new window joins. A tab you are tearing out of a browser is a new window during the drag; it joins on the first scan after you let go (each mouse-up asks for one). A native-tab swap and a window leaving are not held back by the button.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:202-208`, `ObservedTests.a new window observed while the left button is down joins only once an observation shows the button up`, `ObservedTests.a native-tab swap observed while the left button is down still re-binds the window`

### New windows that do not join

`core` · `tested`

A new window does not join when koko does not manage it (a dialog, a panel, an app without a Dock icon; see [Eligibility and first launch](eligibility-and-first-launch.md)) or when its centre is on no display. Such a window is not tracked at all and stays visible in every workspace. The exception is a managed window that lies on no display at all: it is rescued onto the main display and joins the active workspace (see [Parking and rescue](parking-and-rescue.md)). A window that opens minimized joins only once you restore it, at the frame it has then. A window that opens while its app is hidden or in native fullscreen joins like any other and is left alone from the start (no test covers that case through a scan; the first launch does the same and is tested).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:117-123`, `Sources/KokoCore/Eligibility/Eligibility.swift:33`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:15`, `ObservedTests."a new window on another display joins the workspace shown there, and an unmanaged one does not join"`, `ObservedTests.a window first seen minimized joins once it is observed restored`, `FirstLaunchTests.at first launch windows of a hidden app and fullscreen windows are members left alone`

### Closing a window drops it from its workspace

`core` · `tested` · `hand-checked`

When you close a window, koko forgets it on the next scan: its member and its placements leave every workspace, and it is no longer its workspace's most recently focused member. The workspace keeps its zones; nothing remembers that the window was there. Nothing else moves. A window counts as closed only when the CoreGraphics window list no longer has its id, or its app is no longer running. An app that answers without listing a window that CoreGraphics still lists keeps that window. Release gate item 6 checked this: with Chrome windows in workspaces 1 and 2, closing Chrome's window on 2 and then pressing ⌘Tab switched koko to workspace 1.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:86-91`, `:189-192`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `ObservedTests.a window whose id is gone from the CoreGraphics window list leaves its workspace and is no longer tracked`, `ObservedTests.a gone window that was the most recently focused member is no longer remembered as focused`, `ObservedTests.a window missing from an app's answer but still in the CoreGraphics window list keeps its membership and placement`, release gate item 6 (`.scratch/mvp-01-one-display/spec.md:402`, passed per `.scratch/mvp-01-one-display/ledger.md:131`)

### An app that quits: every window is forgotten

`core` · `tested`

When an app quits, the quit itself triggers a scan, and in it all the app's windows leave every workspace, parked or shown, even if CoreGraphics still lists them for a moment (a window counts as gone once its process is no longer running). koko returns no move for this: nothing is restored, parked or focused, and a window that was parked when its app quit is not brought back first; it simply goes. Its members and placements are removed in every workspace, the zones stay (empty), and koko's eligibility decisions about those windows are dropped too, so a later window of the app is judged afresh. Each workspace behaves as if the closed-app policy were "forget": no member is kept for the app, no "missing" entry, no HUD, no relaunch. Every workspace does store a closed-app policy: both places that create a workspace (the first launch and a new workspace) leave it at the default "show missing", and it is saved to and read back from the runtime state file, but no rule reads it to decide anything, and no menu item or setting changes it.

Evidence: `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:46-52`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:58`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:84`, `:88-90`, `:189-192`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:23-39`, `Sources/KokoCore/Workspace/ClosedAppPolicy.swift:1-7`, `Sources/KokoCore/Workspace/Workspace.swift:10`, `:15`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:91-93`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:51-53` (a search of `Sources/` finds `closedAppPolicy` only in `Workspace.swift`), `ObservedTests.a window whose app terminated leaves its workspace even while CoreGraphics still lists it`, `ObservedTests.a window gone from the window list stops being an eligibility sighting`, `RuntimeStateCodecTests.ids encode as plain values and enum cases with their labels` (the policy is in the file)

### An app that relaunches while koko runs: new windows, nothing re-matched

`core` · `untested`

When an app you quit opens again, koko does not recognise its windows: they have a new process id and new window ids, and while koko runs a window is known only by its process id and window id; no matching by app or title happens. Each window that passes the eligibility rule and is centred on a display joins the workspace that display shows at that moment (not the one it was in before), as a new member with a free placement where the app opened it, not in the zone it had. So windows that lived in another workspace before the quit now appear on the current desk and stay there. A fast relaunch whose old and new windows appear in the same scan is not taken for a native-tab swap: that rule pairs windows of one process, and the relaunched app is a new process. If the app reopens a window off every display (for example at the park point it saved when it quit), koko rescues it at once: it is centred on the main display and joins the active workspace, free (see [Parking and rescue](parking-and-rescue.md)). No test runs a quit and a relaunch of the same app and asserts the outcome; the two halves are tested separately (previous behavior and "A window you open joins"), and the random sequences quit and launch apps with the same bundle ids while checking only the invariants. On the owner's Mac, apps launched with koko running were measured joining the active workspace (Issue 06), but that record does not say whether they had been members before.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:92-94`, `:110`, `:117-123`, `:127-151`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:18-29`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:6-21`, `Sources/KokoCore/Workspace/Fingerprint.swift:1-11` (the fingerprint is never matched: its app is read only to pick Zoom's park point, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:156-157`, and its title only by the Debug list, `Sources/KokoCore/Debug/DebugWindowList.swift:38-40`), `Tests/KokoPlatformTests/Support/RandomEngineRun.swift:351-364`, `Tests/KokoCoreTests/Support/RandomEvents.swift:440-463`, `.scratch/mvp-01-hardening/issues/06-how-real-apps-open-in-the-background.md` (Comments)

### A native-tab switch keeps the window's membership

`corner case` · `tested`

Switching native tabs can give a window a new CoreGraphics id. When, in one scan, exactly one window of a running app is gone and exactly one new managed window of that app appears on a display, koko treats them as the same window: it keeps its window key, workspace, placement and focus history, with the new id. A parked member's new tab window sits at its park point, on no display: when the gone window was parked, the app has no new window on any display and exactly one new managed window that lies on no display, that window is the member re-bound and it stays parked instead of being rescued (see [Parking and rescue](parking-and-rescue.md)). Two gone and two new count as two closes and two opens; one gone in one app and one new in another are a close and an open. The rule cannot tell a real swap from closing one window and opening another of the same app within one scan: the new window then inherits the old one's membership and placement, and if the old one was parked in another workspace the new one is parked into it (that last case has no test). No hand check of real native tabs is recorded.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:127-152`, `:182-187`, `ObservedTests.one window id gone and one new for the same pid keep the same window key, membership and placement, with the new binding`, `ObservedTests.two window ids gone and two new for one pid count as two closes and two opens`, `ObservedTests.one id gone in one app and one new in another app are a close and an open`, `RescueTests."a parked member whose native tab swaps at its park point is re-bound and stays parked"`, `RandomSequenceTests` (guard test counts tab swaps)

### Minimized, hidden and fullscreen windows keep their workspace

`core` · `tested` · `hand-checked`

Minimizing a window, hiding its app with ⌘H or putting it in native fullscreen marks it left alone on the next scan; its membership and placement do not change, and switching neither parks nor restores it (see [Switching](switching-and-show-all.md)). When the state ends, the desk follows the window: a shown member of another workspace (for example one you minimized and then switched away from) switches the desk to its workspace and is focused, even mid-drag and even in build mode, which it ends; a parked member of the active workspace is restored to its placement; a parked member of another workspace stays parked; during show all nothing moves. The full rule is in [A window back from being left alone takes the desk with it](switching-and-show-all.md). Release gate item 9 checked the minimize case. Only minimize and ⌘H have comeback tests; leaving native fullscreen follows the same code.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:196`, `:225-240`, `:281`, `Sources/KokoCore/Events/WindowCandidate.swift:38-41`, `ObservedTests.minimizing marks the window left alone and restoring clears it, membership unchanged`, `ObservedTests.hiding the app or entering native fullscreen marks the window left alone`, `LeftAloneComebackTests` (all four tests), `ShowAllTests.a window of another workspace back from being left alone during show all switches nothing`, `EngineDispatchTests.a window restored from the Dock takes the desk to its workspace even when the parks before it landed late`, release gate item 9 (`.scratch/mvp-01-one-display/spec.md:405`)

### An app that stops answering keeps its windows

`safety` · `tested`

Each app's windows are read within 3 s. An app that does not answer in time, or whose read fails, is reported as not answering, never as an app with no windows: its windows keep their workspace, placement, title and left-alone state, and the other apps' windows are read without waiting for it. While it hangs, its new windows do not join and its title and left-alone changes are not seen; a window it closes still leaves (CoreGraphics' list decides), and if it quits, its windows leave. The 2-second id check does not cancel a scan that is waiting on a hung app.

Evidence: `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14`, `:35-51`, `Sources/KokoPlatform/WindowSystem/AppAnswer+Reading.swift:7-12`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:14-17`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:108`, `AppAnswerReadingTests.a read that failed is not answering, never an app with no windows`, `ObservedTests.every window of an app reported as not answering keeps its membership and placement`, `EngineTests.an app that hangs past the timeout is not answering, the others answer, and the scan does not wait for it`, `EngineObservingTests.the window-id set check leaves a scan in flight to finish, even one waiting on a hung app`

### Title changes

`corner case` · `tested`

On each scan, a window's non-empty title replaces the one koko remembers; an empty or missing title keeps the old one. Today the title is only shown in the Debug submenu's window list and saved in the runtime state; nothing matches on it. A title-only change is written to disk 3 s later (sooner on a lock, a quit or any other write). koko listens to no title-changed notification, so a title change alone is picked up only by the next scan something else triggers.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:282`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:20-28`, `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:8`, `:37-53`, `ObservedTests.an empty title leaves the fingerprint's title unchanged and a non-empty one replaces it`, `EngineRuntimeStateTests.a title-only change is written once, after the debounce`

### A window moved to another display leaves, and rejoins there

`corner case` · `tested` · `hand-checked` · `multi-display`

With the displays unchanged, a tracked window whose centre is now on a display other than its own (`TrackedWindow.display`, the display it joined or was last restored on) leaves every workspace and is no longer tracked. At the next observation with the button up it joins the workspace shown on its new display as a new member, with a new member id, a free placement where it is, no zone placement and no focus history. This holds from the MacBook to the AW2724HF and back, until MVP 03 Issue 06 moves its membership instead. Exceptions: a shown window sitting at its own park point (a restore that failed or is still under way) and a window koko is still moving stay members (see [Parking and rescue](parking-and-rescue.md)), and so does a window you are dragging until you drop it, when the cursor decides (see [Zones, drag and snap](zones-drag-and-snap.md#dragging-a-window-onto-another-display)); during a display change no window leaves for this reason (see [Displays](displays.md)). A window dropped by a drag with the cursor on another display leaves the same way (see [Zones, drag and snap](zones-drag-and-snap.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:298`, `:305-318`, `ObservedTests.a window now centred on another display, with the display configuration unchanged, leaves its workspace`, `MembersOnEveryDisplayTests."a window moved from the MacBook to the AW2724HF leaves its workspace and rejoins there as a new member"`, `ObservedTests.a shown window centred on another display stays in its workspace only while at its own park point and not left alone`, `:314-316` (the drag exception), `DropTests.the dragged window seen centred on another display stays, and the drop on a zone snaps it`, `DropTests.during a drag another window centred on another display still leaves`. Hand checks (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the MacBook main with the AW2724HF above, a tracked window moved onto the AW2724HF by Accessibility left its workspace and stayed visible there across switches; moved back onto the main display, it joined the active workspace. With the AW2724HF main with the MacBook below and Issue 22 installed, a tall TextEdit window whose centre crossed onto the MacBook mid-drag stayed in its workspace and snapped, three runs out of three (`scripts/smoke.sh zones`). A move by another app or a keyboard tool was not checked, and with the AW2724HF main only the drag was.

### Locks, sleep glitches and lost permission change nothing

`safety` · `tested` · `hand-checked`

A scan taken while the screen is locked, or one that reports no display (a sleep or wake glitch), is ignored entirely: no window joins or leaves. Release gate item 13 locked the screen for a minute and found every workspace still holding its windows. While the Accessibility permission is revoked no scan runs at all, so nothing joins or leaves until it is granted again (see [Permissions and setup](permissions-and-setup.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:26`, `Sources/KokoPlatform/Engine/Engine+Trust.swift:26-31`, `ObservedTests.while the session is locked a window missing from the observation keeps its membership and a new window does not join`, `ObservedTests.in an observation with zero displays a window missing from it keeps its membership and a new window does not join`, `EngineObservingTests.revocation cancels the scan in flight, so its observation never reaches the core`, release gate item 13 (`.scratch/mvp-01-one-display/spec.md:409`)

### The rules that guard membership

`safety` · `tested`

Eight invariants describe the state after every event. Those about membership: every tracked window is a member of exactly one workspace and every member points at a tracked window (so a member with no window, a "missing app", cannot exist today); every member has a placement for the current display configuration; every tracked window's display is a connected display; in the normal and building views a tracked window is shown exactly when its workspace is shown on some display, and then its display is that one, left-alone windows exempt (not checked while a display change seen with the button down waits for its re-assert). Joining adds a window, its member and its placement together, and forgetting removes all three from every workspace. The checker runs only in tests (after every step of the reducer tests and of the core and Engine random sequences, which open, close, retitle, minimize, hide and hang windows and apps, swap tabs, and quit and launch apps); the running app never checks them.

Evidence: `Sources/KokoCore/Workspace/Invariant.swift:3-22`, `Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:21-61`, `:89-92`, `InvariantTests.the checker reports a window that is a member of two workspaces`, `InvariantTests.the checker reports a member whose window is not tracked`, `InvariantTests.the checker reports a member without a placement for the current display configuration`, `InvariantTests."the checker reports a tracked window on a display that is not connected"`, `InvariantTests."the checker reports a parked member of the workspace shown on the side display"`, `InvariantTests."the checker reports a shown window whose display is not the one showing its workspace"`, `RandomSequenceTests.a thousand random events keep every invariant and the same seed replays to the same state`, `EngineRandomSequenceTests`

## Not covered

- An app that quits keeps its place in the workspace (a "missing" entry, a HUD, a reopen). Its windows are forgotten instead. (Why: missing apps are out of MVP 02 scope, `docs/decisions/mvp-02-scope.md`; `.scratch/mvp-01-one-display/spec.md:387` says MVP 01 always forgets.)
- An app's windows that reopen after a quit go back to their old workspace and zone. They join the active workspace at the frame the app chose. (Why: missing-app members and re-matching are out of MVP 02 scope, `docs/decisions/mvp-02-scope.md:45-46`; the fingerprint is kept up to date but never matched against a new window.)
- Choosing what happens when an app quits, per workspace. Every workspace stores a closed-app policy, but nothing in the menu or build mode shows or changes it, and no rule reads it. (Why: same Out of Scope line, `.scratch/mvp-01-one-display/spec.md:387`.)
- A window that reopens partly off-screen while koko runs, with its centre off every display but still overlapping one, is pulled back. It is not: only a window that lies on no display at all is rescued while koko runs, and one centred on no display is not tracked either. (Why: MVP 02 Issue 04 rescues only windows on no display, so a window pushed partly past an edge stays where the user put it.)
- A new window opens in the workspace it "belongs" to (per-app home workspaces). It always joins the active one. (Why: out of scope for MVP 01, OQ-11.)

## Multiple displays

- A new window centred on a display other than the main one joins the workspace shown there, with a free placement on that display; this includes the windows of an app that relaunches onto a second display. Hidden, it parks at the main display's corner until MVP 03 Issue 05. Core-tested with `Fixtures.sideDisplay` and on arrangements A and B (`ObservedTests."a new window on another display joins the workspace shown there, and an unmanaged one does not join"`, `MembersOnEveryDisplayTests`), Engine-tested on A and B (`EngineEveryDisplayTests`). Not checked by hand; the Issue 06 launch timings were taken with the main display only.
- A tracked window moved onto a display other than its own leaves its workspace and rejoins there at the next observation as a new member; a shown window still at its park point stays even when another display holds its centre (when no parking corner is clear), and so does a window koko is dragging until the drop. Tested with two displays (`ObservedTests.a window now centred on another display, with the display configuration unchanged, leaves its workspace`, the park-point table test, the `DropTests` drag-exception tests). The drag case was found by hand with a display below the main one (Issue 22). Hand-checked on 2026-11-21: with the MacBook main and the AW2724HF above, a window moved onto the AW2724HF by Accessibility left its workspace and stayed visible across switches, and moved back it joined the active workspace; with the AW2724HF main and the MacBook below, the drag fix passed `scripts/smoke.sh zones` three runs out of three. The park-point case was not checked by hand.
- A new window joins the workspace of the display holding its centre even when most of it hangs onto another display; only the centre counts. Code only (`WorkspaceState+Observed.swift:127`); no test uses a window straddling two displays.
- Windows on a display other than the main one are tracked, so a display change keeps them in their workspace: until MVP 03 Issue 07 that workspace hides and its windows are parked on the main display (see [Displays](displays.md#every-connected-display-shows-a-workspace)). An unknown managed window centred on a display in the scan that sees the change still joins the workspace shown there (joins are not held back by a display change, only leaves and escapes are). Core-tested (`MembersOnEveryDisplayTests."a display change hides the AW2724HF's workspace, parks its windows and keeps every member"`); no hand check with multiple displays recorded.
- A native-tab swap is recognised when the new tab window is centred on a display, or, for a parked member, when it lies on no display at all (its park point). Code only for a display other than the main one (`WorkspaceState+Observed.swift:122-131`, `:143-160`); the swap tests use the main display only (`ObservedTests`, `RescueTests."a parked member whose native tab swaps at its park point is re-bound and stays parked"`). No hand check with multiple displays recorded.
- The running rescue of a window that lies on no display (see "New windows that do not join" and "An app that relaunches while koko runs") is tested with the main display alone and with a side display: a stray below both displays is rescued, while a new window on the side display joins the workspace shown there, one pushed past its outer edge and still partly on it is neither rescued nor tracked, and a side window an unplug leaves off every display is parked on the main display, as a member of its hidden workspace, and never rescued (`RescueTests`). No hand check with multiple displays recorded.
- The left-alone comeback during a display change: if the button is down, the comeback's moves stand and the desk re-assert waits; otherwise the re-assert replaces them. See [Displays](displays.md). `DisplayChangeTests.a display change while the left button is down re-asserts the desk once the button is up` covers the re-assert, not a comeback in the same scan.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 2 s | Interval of the window-id check that asks for a scan when the set of CoreGraphics ids changed | `Sources/KokoPlatform/Engine/Engine+Observing.swift:6` |
| 3 s | How long one app's window read may take before it counts as not answering | `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14` |
| 1 s | Accessibility messaging timeout on each app and window element | `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:16` |
| 3 s | Delay before a title-only change is written to disk | `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:8` |
| 5 s | How long an unmanaged-looking new window is re-decided (see eligibility) | `Sources/KokoCore/Eligibility/Eligibility.swift:10` |
| exactly 1 gone + 1 new per app | What counts as a native-tab swap | `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:140-151` |

## Divergences

- None found. Issue 08 (membership follows windows) and the left-alone part of Issue 18 match the code.

## Open points

- While an app hangs, every scan waits up to 3 s for it, and any new trigger (a move, a focus change, an app activation) cancels the running scan and starts another. Read from the code, frequent triggers could keep every observation from landing until there is a 3 s gap, delaying joins and leaves for all apps. No test drives repeated triggers during a hang. `Sources/KokoPlatform/Engine/Engine+Observing.swift:17-26`.
- Whether real apps reopen a window at the park point after quitting while it was parked (macOS may constrain the frame on screen) is not measured. If they do, the running rescue brings it back (MVP 02 Issue 04); no hand check of that is recorded.
- How a native fullscreen exit reaches koko: no fullscreen notification is watched, so it relies on a move or resize notification (or another trigger). Not hand-checked.
- Apps without a bundle id all share the empty bundle id in a member's `app`. Nothing matches windows on it today (`Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:46-50`), but the bar's snapshot lists a workspace's apps by bundle id, so such apps would appear there as one entry (`Sources/KokoCore/BarSnapshot/BarSnapshot.swift:70-74`; see [Bar bridge](bar-bridge.md)). It matters once windows are matched by app.
