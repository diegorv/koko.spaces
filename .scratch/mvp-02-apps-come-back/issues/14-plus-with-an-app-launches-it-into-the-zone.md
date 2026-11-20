# 14: "+" with an app launches it into the zone

**What to build:** the "+" of Issue 13 also lists apps, running and installed (UX-12, story 7). Picking one launches it into that zone (story 8, app half): the reducer plans the launch through Issue 04's planner, returning one `launch(BundleID)` effect with a claim; Issue 11's launcher carries it out, and the app's new window fills the claimed member as Issue 10 fills it.

- **The app list comes from the platform.** A new seam (SW-15) in Sources/KokoPlatform/Apps/: a protocol, working name `AppCatalog`, with a live implementation and a hand-written fake (SW-22), answering a list of value snapshots (bundle id, name, whether it runs) that KokoCore takes as plain data (SW-14, SW-43). It is read when the "+" opens and never stored in `WorkspaceState`. The live one lists the running regular apps, as LiveWindowSystem reads them (Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:22-26), and the installed apps it finds by scanning /Applications, /System/Applications and ~/Applications with their subfolders (such as Utilities), never looking inside an `.app` bundle, reading each bundle's id and name from its Info.plist. Background-only apps (`LSBackgroundOnly`) and agent apps (`LSUIElement`) are left out, and so is koko itself.
- **The model** (Issue 13's `BuildModeZonesModel`) gains the app entries: running and installed, one per bundle id, without koko itself. The "+" list shows windows first (Issue 13: grouped by workspace, in workspace-number order), then running apps, then installed apps that do not run, each group alphabetical by name.
- **The pick**: a new `Event` case, working name `pickApp(BundleID, workspace: WorkspaceID, zone: ZoneID)`. The zone must be in the workspace's zone layout on the main display for the current configuration; otherwise, or for an unknown workspace, nothing changes. An app that already has a claim in flight gets no second `launch` effect (Issue 04's rule, SW-12). The pick leaves a new missing member in that zone, holding the claim: a new member id, the app's bundle id, the zone as its placement in the current configuration, no window, and a fingerprint snapshot of the app with no title, so Issue 02's title match never fills it and only the claim does. If the launch fails or gives up, the member stays missing: offered in the HUD under show, launched again under reopen (under forget, see the question below). An app that is already running is launched anyway, like any other: an open of a running app usually creates no new window (from memory, app-dependent), so its claim may wait for the give-up, about 20 s, with its activations handed back meanwhile (D5).
- **While the claim is alive** (until `launchFinished` or the give-up, D5), the app's activations cause no workspace switch, no build-mode bring-in and no sibling focus, and koko gives focus back to the active workspace's focused window. Issue 10 builds that rule; this Issue pins it for a pick made in build mode, where the bring-in (Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:42-44) would otherwise take the launching app's window. A window bound for a workspace that is no longer active by the time it appears is parked (D5, D7).
- **The ✕ on a claimed member**: `memberRemoved` (Issue 13) also ends that member's claim, so Issue 10's invariant holds (a claim with no window names a missing member, and a claim with a window names the member that holds it). Issue 13 builds that end when Issue 04 has landed before it; this Issue then pins it with a test for a pick's claim, and builds it only if Issue 13 did not.
- **The UI**, verified by hand (SW-24): the app entries in the same "+" surface as Issue 13's windows.

**Files:** Sources/KokoPlatform/Apps/AppCatalog.swift, Sources/KokoPlatform/Apps/LiveAppCatalog.swift, Tests/KokoPlatformTests/Support/FakeAppCatalog.swift, Sources/KokoCore/BuildMode/BuildModeZonesModel.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+PickApp.swift, Sources/KokoCore/Workspace/WorkspaceState+MemberRemoved.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Sources/KokoSpaces/ZonePickerView.swift, Tests/KokoCoreTests/PickAppTests.swift, Tests/KokoCoreTests/BuildModeZonesModelTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/LiveAppCatalogTests.swift

**Files, in detail:** Sources/KokoPlatform/Apps/AppCatalog.swift (new), Sources/KokoPlatform/Apps/LiveAppCatalog.swift (new), Tests/KokoPlatformTests/Support/FakeAppCatalog.swift (new), Sources/KokoCore/BuildMode/BuildModeZonesModel.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+PickApp.swift (new), Sources/KokoCore/Workspace/WorkspaceState+MemberRemoved.swift (the claim end, only if Issue 13 did not build it), Sources/KokoSpaces/KokoSpacesApp.swift (wiring), Sources/KokoSpaces/ZonePickerView.swift (Issue 13's "+" popover, working name), Tests/KokoCoreTests/PickAppTests.swift (new), Tests/KokoCoreTests/BuildModeZonesModelTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift (exhaustive switches only), Tests/KokoPlatformTests/LiveAppCatalogTests.swift (new)

**Blocked by:** 11, 13

**Status:** needs-info

**Notes:**

- Why needs-info: only the forget question under "Open for the owner" below; it changes a claim end and a criterion. Every other question is answered (Comments).
- Why 11: it brings the Engine's launcher, queue and timers, and through 10 and 04 the planner, the claim and the fill of a claimed member. Why 13: the "+" surface, its model and `memberRemoved`.
- What exists at 010992d: nothing lists installed apps. The only LaunchServices call is `NSWorkspace.shared.urlForApplication(withBundleIdentifier:)`, to look up an app's name (Sources/KokoSpaces/KokoSpacesApp.swift:99). Running regular apps are read at each observation (Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:22-26), koko's own process left out (:23-26), and are not kept in the state.
- A claim is transient (D3): out of state.json, reset in relaunch, with a `launch` logger. Issue 04 builds the transient claim and Issue 11 the `launch` logger; nothing here persists the pick.
- `NSWorkspace.OpenConfiguration.createsNewApplicationInstance` defaults to NO, so a running app is reused (read in the macOS SDK header at triage). Whether a running app then opens a new window was not checked and varies by app; a pick of a running app may wait for the give-up (accepted by the owner).
- Adding an `Event` case breaks the exhaustive switches in Tests/KokoCoreTests/RandomSequenceTests.swift (:107-183 and :267-298 at 010992d; Issues 04, 10 and 13 add cases before this); add the case there and change no count or assertion. Any other existing test that fails: stop and ask.
- **Test first** (SW-23): the model with a fake app list; the pick's state and effects with invariants after each step; the live catalog against a temporary folder of `.app` bundles with an Info.plist each (its folders are injected; the composition root passes the three above). Run them and see them fail.
- The owner checks the app pick on screen, its focus and the size of the jump, through the release gate (SW-24).

Decided by the owner (2026-11-20, Comments):

- **Installed apps** are found by scanning the three folders with their subfolders. The other ways were a Spotlight query and a LaunchServices listing.
- **Left out:** background-only and agent apps (`LSUIElement`), and koko itself (the main session's reading, not asked; the owner can overrule).
- **Order:** windows first, grouped by workspace (Issue 13), then running apps, then installed apps, each group alphabetical.
- **A running app** is launched anyway. The other ways were offering its windows, or listing it only when it has no window.
- **A pick leaves a missing member** in the zone, holding the claim, which matches Issue 04's per-member claim and Issue 10's invariant. The other way was a claim alone.

**Open for the owner:**

- **A pick in a workspace whose policy is forget.** The pick leaves a missing member holding the claim, but Issue 01's answer (e) says a forget workspace never holds a member without a window, and Issues 04, 07 and 13 rely on it. Between the pick and its window, and after a launch that fails or gives up, such a member breaks that rule.
  - (a) The rule bends only while the claim lives: when a claim ends with no window (`launchFailed`, `launchGaveUp`, its pid gone), a member of a forget workspace is forgotten with it, so a forget workspace keeps no missing member after the launch. One more claim end, built here, and a test.
  - (b) The member stays until its ✕, as the option the owner chose described it ("under forget it stays until its ✕"). Issue 01's sentence then gains this exception; Issue 04 plans nothing for it, Issue 07 shows it as missing, and Issue 13 gives it an enabled ✕. No code here.

**Rules:** SW-12, SW-14, SW-15, SW-16, SW-20, SW-22, SW-23, SW-24, SW-40, SW-43; ADR-0002, ADR-0005.

- [ ] Model tests with a fake app list: running and installed apps appear once per bundle id, without koko, after the windows: running apps first, then installed apps that do not run, each alphabetical by name.
- [ ] Reducer tests: picking an app for a zone returns one `launch` effect and leaves a new missing member in that zone, with no window, holding its claim; a zone not in the layout and an unknown workspace change nothing (one `@Test(arguments:)` table); a second pick of the same app while its claim is alive returns no second `launch` effect.
- [ ] A reducer test: picking an app that already runs, with one of its windows tracked, returns one `launch` effect and leaves the member and its claim as for an app that does not run.
- [ ] A reducer test for the owner's answer on a pick in a workspace whose policy is forget.
- [ ] A reducer test: in build mode, while a pick's claim is alive, an activation of that app brings no window in, switches nothing, and returns the focus of the active workspace's focused window (D5).
- [ ] A reducer test: `memberRemoved` on a member holding a pick's claim removes the member and the claim, and the invariants hold (D3); the end itself is built here only if Issue 13 did not build it.
- [ ] A Platform test of the live catalog against a temporary folder: an app at the top level and one in a subfolder are listed with their bundle id and name; an `LSUIElement` app, an `LSBackgroundOnly` app and koko's own bundle id are not; nothing inside an `.app` bundle is listed.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: the owner chose the full split (D8). This Issue is the "+" with an app; the running-window "+" and the ✕ are Issue 13. It waits for Issue 11 (and so 10 and 04) instead of 04 alone, because the pick needs the launcher as well as the claim.
- 2026-11-19, triage: a launch claim is transient (D3), and under Issue 10's widened invariant a claim with no window names a missing member, and a claim with a window names the member that holds it. So the ✕ on a claimed member ends its claim, and a pick that leaves no member needs that invariant changed.
- 2026-11-19, triage: while a launch claim is alive, the app's activations cause no switch, no bring-in and no sibling focus, and koko hands focus back; the claim lives until `launchFinished` or the give-up (D5). This covers a pick made in build mode.
- 2026-11-19, triage: a window that fills a missing member of a workspace that is not active becomes that member and is parked (D7, D5). This covers a picked app whose window appears after the user has left the workspace.
- 2026-11-20, owner: installed apps are found by scanning /Applications, /System/Applications and ~/Applications, with subfolders such as Utilities.
- 2026-11-20, triage: background-only and agent apps (LSUIElement) are left out; koko itself is left out (conventional reading, not asked; the owner can overrule).
- 2026-11-20, owner: order: windows first (grouped by workspace, Issue 13), then running apps, then installed apps, each group alphabetical.
- 2026-11-20, owner: picking an app that is already running launches it anyway (the claim may wait for the give-up).
- 2026-11-20, owner: a pick leaves a missing member in the zone, holding the claim.
