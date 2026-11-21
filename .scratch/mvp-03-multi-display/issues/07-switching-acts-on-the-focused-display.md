# 07: Switching, back and ⌘Tab act on the focused display

**What to build:** Real workspace-per-monitor switching (owner decision 1, owner questions 1 and 2). Until now hotkeys, menu rows and the switch URL act on the main display. From this Issue they act on the focused display, and a switch changes that display alone. Line numbers below are from main at 9320820; Issues 02-06 move them.

The focused display:
- Add the transient `focusedDisplay: DisplayID?` to WorkspaceState, next to `focusedWindow` (`Sources/KokoCore/Workspace/WorkspaceState.swift:25-28`). `targetDisplay = focusedDisplay ?? main`.
- It is set by activating a tracked shown window: branch 1 of `activate` (`WorkspaceState+Activated.swift:30-34`) and the sibling focus of branch 2 (`:35-39`). It takes that window's display.
- It is set by every pointer `.down`, with or without a window under the cursor (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:10-12`), to the display under the location. PointerService already sends `.down(location:, window: nil)` over the bare desktop (`Sources/KokoPlatform/Pointer/PointerService.swift:171-179`), so a click on the bare desktop of a display with an empty workspace targets that display.
- It is set by every switch, to the display that switched.
- koko's own activation and untracked windows leave it alone (`WorkspaceState+Activated.swift:22-29` clears only `focusedWindow`).
- It resets at relaunch, with the other transient fields (`WorkspaceState+Relaunch.swift:28-33`), and is cleared when its display goes away (Issue 06's re-assert then focuses on the main display).
- It is never saved. A stored property left out of `CodingKeys` (`WorkspaceState.swift:65-69`) is not encoded. `RuntimeStateChange.persistedPart` (`Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:22-28`) blanks it, so a change of `focusedDisplay` alone writes no state.json.

Switching:
- `Event.switchToNumber` (`Sources/KokoCore/Events/Event.swift:21`) gains `display: DisplayID?`. Nil means the target display. Hotkey bindings send nil (`Sources/KokoCore/Hotkeys/HotkeySettings.swift:60`).
- `SwitchURL` (`Sources/KokoCore/Events/SwitchURL.swift:10-20`) parses an optional `display=`, the `DisplayID.key` form `uuid#index` (`Sources/KokoCore/Displays/DisplayID.swift:13-14`). In a URL a raw `#` starts the fragment, so the key's `#` is sent percent-encoded: `display=<uuid>%23<index>`. URLComponents decodes it, so `queryItems` yields `uuid#index`. A raw `#` leaves the query value without its index; that key, an unknown key and a malformed one fall back to the target display. `AppDelegate.application(_:open:)` (`Sources/KokoSpaces/AppDelegate.swift:25-37`) passes it on.
- `switchTo`, `switchTo(number:)` and `switchToPrevious` (`WorkspaceState+Switch.swift:15-38`, `WorkspaceState+Send.swift:4-9`) act on the target display. Switching a hidden workspace N onto display D sets shown[D] = N and previous[D] to the old one, then re-asserts D alone. D's old members park at D's corner, and N's members come back at their placements mapped into D's visibleFrame. The other display gets no effect. A menu row sends its item's action, `.switchTo` for a workspace row (`Sources/KokoPlatform/Engine/Engine+Menu.swift:6-9`), so it acts on the target display too.
- Collision (owner question 1): when N is already shown on another display E, no window moves. `focusedDisplay` becomes E, and E's front member is focused (its lastFocused when shown, else its lowest-key shown member), or `.activateKoko` when E shows no window. ⌃⌥⌘B follows the same rule. This replaces Issue 03's "koko takes the keyboard".
- ⌃⌥⌘B uses previous[targetDisplay].
- A hidden workspace shown on a display other than the one its placements name maps its free frames proportionally and its zone fractions into that display's visibleFrame (`frame(of:in:on:)`, `WorkspaceState+Switch.swift:163-171`, with the mapping helper from Issue 04).
- `focusEffect` (`WorkspaceState+Switch.swift:178-184`) works on the switched display's workspace.
- Show all still ends on any switch on any display and re-asserts every display (Issue 04).

⌘Tab, Dock and comeback:
- Branch 4 of `activate` (`WorkspaceState+Activated.swift:40-48`) and `followComebacks` (`WorkspaceState+Observed.swift:225-240`) show the owner workspace on the window's last display (`TrackedWindow.display`) when it is connected, else on the target display. A window of a workspace shown on some display just takes focus.
- The sibling search of branch 2 (`shownActiveMember`, `WorkspaceState+Activated.swift:63-77`) covers every shown workspace, the focused display first.
- Focusing a window on the other display still goes through raise then activate (`Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:24-25`).

`activeWorkspace` (`WorkspaceState.swift:57-59`) goes away. In its place come `shownWorkspace(on: DisplayID)` and `targetWorkspace` (the workspace shown on the target display), so the compiler flags every call site and each one chooses. On main at 9320820 there are 56 reads of `activeWorkspace`, `desk.active` and `desk.previous` in 24 files. Those that stay on the main display until a later Issue read `shownWorkspace(on: main)` and say so in their doc comment:
- the status menu label and checkmarks, and the bar snapshot's `active` (until Issue 09);
- the focus border (`FocusBorderModel.swift:18`) and snapping (until Issue 11);
- new workspace, build mode, the build-mode panel and the name prompt (until Issue 12).
Without this, the menu label and the border would silently follow the focused display before their own Issues.

Divider resize stays on the main display until Issue 13. A switch can now show a zoned workspace on the AW, so `moveDividers` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:94-144`, which measures against `main.visibleFrame` at `:102` and `:133`) applies only when the grabbed window's display is the main display. On any other display a resize records a free placement at the dropped frame and leaves the layout alone.

Smoke tooling: `scripts/smoke/pointer.swift` is new. It moves the pointer onto a given display and clicks the bare desktop there. `scripts/smoke.sh` builds it with probe, ax and drag (`scripts/smoke.sh:31`). `displays.py` uses it: a click on the AW's bare desktop, then a ⌃⌥⌘ + digit hotkey (`kk.key`), must switch only the AW. `kk.switch(n, display=None)` (`scripts/smoke/kk.py:61-62`) builds the URL with `urllib.parse.quote(key, safe="")`. Without a display it sends the main display's key from `kk.screens()`, so the existing suite keeps acting on the main display wherever focus is.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Events/SwitchURL.swift, Sources/KokoCore/Hotkeys/HotkeySettings.swift, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Sources/KokoCore/RuntimeState/RuntimeStateChange.swift, Sources/KokoSpaces/AppDelegate.swift, Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift, Sources/KokoCore/Drag/FocusBorderModel.swift, Sources/KokoCore/Drag/ZoneOverlayModel.swift, Sources/KokoCore/NamePrompt/NamePromptModel.swift, Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoPlatform/Engine/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke.sh, scripts/smoke/kk.py, scripts/smoke/pointer.swift, scripts/smoke/displays.py, scripts/smoke/parking.py, docs/spec/switching-and-show-all.md, docs/spec/send-and-hotkeys.md, docs/adr/0010-a-workspace-per-display.md

**Blocked by:** 06

**Status:** ready-for-agent

**Notes:**

- Owner questions 1 (N already shown on the other display) and 2 (which display a hotkey acts on) apply. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- Known limitation for the spec: `focusedDisplay` can drift after a late post-scan activation or a click into an ineligible dialog. The wrong display then switches, which is visible and recoverable (ADR-0010 accepts it).
- koko's own activation (`.activateKoko`, Issue 20 of MVP 02) arrives as an activation of an app with no tracked window. It must keep `focusedDisplay`, or every switch to an empty workspace would send the next hotkey to the main display.
- The bar's pills keep sending display-less URLs until the dotfiles follow-up (Issue 09). A pill click is a pointer `.down` on that bar's display, so a display-less pill URL switches the bar's display once the `.down` has been handled (`PointerService.swift:171-179` reads the window list first, so the order is not guaranteed). An Engine test pins that a `.down` on the AW followed by `switchToNumber(n, display: nil)` switches the AW.
- Owner question 6 applies to one case here. Until Issue 10, a zone placement shown on another display resolves to its zone in the layout of the display its placement names, mapped into the showing display's visibleFrame (Issue 02's `frame(of:in:on:)`). This is interim until Issue 10, which builds the owner's answer (one layout that follows the workspace).
- Multiple displays: real workspace-per-monitor switching starts here. Status after this Issue: core- and Engine-tested on fixtures A and B; switching hand-checked by the owner in A and B; ⌘Tab to a window on the other display hand-checked once; lid closed core-tested only.

- [ ] Test first (SW-20): on fixture A, after activating a window on the AW2724HF, ⌃⌥⌘3 shows workspace 3 on the AW and parks only the AW's old windows at the AW's corner. The MacBook gets no effect.
- [ ] Test first: a pointer `.down` over the AW's bare desktop (window nil) sets `focusedDisplay` to the AW, and koko's own activation afterwards does not clear it.
- [ ] Test first: ⌃⌥⌘ + digit N for the workspace shown on the other display yields only a focus of that display's front member, or `.activateKoko` when it shows no window, and moves `focusedDisplay` there.
- [ ] Test first: a switch on the AW sets `focusedDisplay` to the AW, and unplugging the focused display sets it to nil.
- [ ] Test first: activating a parked window of an app that has a shown member on each display focuses that sibling, the focused display's first.
- [ ] Test first: ⌃⌥⌘B on the AW toggles the AW's previous workspace and leaves the MacBook alone.
- [ ] Test first: ⌘Tab to a parked window of a hidden workspace last shown on the AW shows that workspace on the AW. A comeback (`followComebacks`) does the same.
- [ ] Test first: a workspace with free placements on the MacBook, switched onto the AW, gets frames inside the AW's visibleFrame, and its zoned windows land at the same fractions of the AW's visibleFrame.
- [ ] Test first: SwitchURLTests, from raw strings, cover `display=<uuid>%23<index>` (picks that display), `display=<uuid>#<index>` unencoded (falls back to the target display and names no display), an unknown key, a malformed key, and none.
- [ ] Test first: with `focusedDisplay` on the AW, the status menu label and checkmarks, the bar snapshot's `active` and `FocusBorderModel` still use the main display's workspace.
- [ ] Test first: a resize by an edge of a zoned window shown on the AW changes no zone rect and records a free placement; the same resize on the main display still moves the divider.
- [ ] Test first: a RuntimeStateChange test shows that a change of `focusedDisplay` alone does not write state.json, and a relaunch starts with it nil.
- [ ] Test first: EngineHotkeyTests or EngineTests: a hotkey press after an activation on the AW targets the AW, and a pointer `.down` on the AW followed by a display-less switch URL switches the AW. EngineMenuTests: menu rows act on the target display.
- [ ] A random-sequence guard counter for "a switch left the other display untouched" fails if no run ever exercises it.
- [ ] The Comments list every reviewed `activeWorkspace`, `desk.active` and `desk.previous` call site and what it now reads.
- [ ] docs/spec/switching-and-show-all.md and docs/spec/send-and-hotkeys.md state the focused-display rule, the collision rule, the drift limitation, and each behaviour's multi-display status.
- [ ] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): typing in a window on the AW and pressing ⌃⌥⌘2 switches only the AW. `scripts/smoke.sh displays` and `parking` pass in arrangements A and B, and the existing smoke suite still passes (`kk.switch` without a display sends the main display's key).
- [ ] The typecheck check and the full suite pass.

## Comments
