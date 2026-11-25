# Audit findings: explicit-cli
Generated from `.scratch/workspace-move-swap/work/audit-implicit-effects.raw.json` (2026-11-24: 20 Sonnet finders, each checked by an Opus verifier; refuted findings dropped, verdict shown). Grouped by keyword, so a few findings may belong to a neighbouring feature. 3 high, 23 medium, 40 low.

## [high] koko switch silently becomes a focus-only operation when another display shows the workspace

- Slice: switch; verdict: confirmed
- Today: If the requested workspace is already shown on a display other than the target one, `switch` does not show it on the target display. It changes no `shown` or `previous` entry, makes the other display the focused display and focuses its front window (or activates koko if that display has no window). The CLI reports this only after the fact, as `focusOnly: true` with `display` set to the other display.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:44-47, Sources/KokoCore/Command/CommandResolver.swift:70-74, Tests/KokoPlatformTests/EngineRequestTests.swift:589-609, Tests/KokoCoreTests/CommandResolverTests.swift:145-150, skills/koko/SKILL.md:58-59,133
- Proposed: When --display is given explicitly and another display shows the workspace, refuse (code refused) with a hint naming `koko move-workspace`/`koko swap` and `koko focus <key>`. Keep the focus-only behaviour for the hotkey, the URL without display= and the menu.

## [high] koko switch without --display acts on the implicit 'focused' display, which the CLI call itself can change

- Slice: switch; verdict: confirmed
- Today: With no `--display`, the resolver uses the selector 'focused', which is `targetDisplay` = focusedDisplay ?? main display. The focused display is inferred from the last activated window, mouse-down, switch, or the display a window moved to. The CLI accepts the omission, but move-workspace requires `--display` and calls it 'part of what the command means'. SKILL.md tells agents to pass `--display` on two displays. Every successful switch also sets focusedDisplay as a by-product (Switch.swift:43/48). So a later command that relies on the implicit target (`send`, `zone`, `delete`, `new` without --display) acts on a display the earlier switch picked.
- Evidence: Sources/KokoCore/Command/CommandParser.swift:66-82, Sources/KokoCore/Command/CommandResolver.swift:716-737, Sources/KokoCore/Workspace/WorkspaceState.swift:115, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:45,48, skills/koko/SKILL.md:55, docs/spec/switching-and-show-all.md:34-38
- Proposed: Require --display on `koko switch` (usage error, exit 2, before any connection), accept `focused` as the explicit opt-in, and keep the inferred display for the hotkey, URL and menu only. See the missed finding on `focused` silently becoming main.

## [high] Omitted --display silently means the focused display, and --if-rev cannot guard it

- Slice: implicit-targets; verdict: confirmed
- Today: With no --display the selector is "focused", which resolves to targetDisplay = focusedDisplay ?? main at the moment the request runs. focusedDisplay is moved by any activated tracked window, any left mouse-down (even on the bare desktop or a click that activates nothing), the last switch, and a window crossing displays. It falls back to the main display after a relaunch or when the focused display unplugs. The focused display is deliberately left out of the revision (ReadModel.revisionKey builds the model with live: nil), so an agent that reads `koko state`, sees focusedDisplay = A, and runs `koko template Halves --if-rev <rev>` can have the owner click on display B in between. The revision is unchanged, so the command passes the check and rewrites the layout of the workspace shown on B.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:716-735, Sources/KokoCore/Workspace/WorkspaceState.swift:115, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-18, Sources/KokoCore/ReadModel/ReadModel.swift:271-276,334-341, docs/spec/cli.md:585, skills/koko/SKILL.md:52
- Proposed: As proposed: with two or more displays connected, the CLI refuses an omitted --display with no_such_display, the keys as choices and the hint "pass --display". `--display focused` stays available as a choice the caller types. Hotkeys are unchanged.

## [medium] koko://switch with a disconnected display= silently switches the focused display instead

- Slice: switch; verdict: confirmed
- Today: `connected(display) ?? targetDisplay` replaces a named display that is not connected with the focused display. The CLI refuses an unknown display with no_such_display, but the URL path and the `.switchTo`/`.switchToNumber` events fall back. The test is called 'one naming a display that is gone acts as none'.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:75-78, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:155-159, Sources/KokoSpaces/AppDelegate.swift:30-45, Sources/KokoCore/Events/SwitchURL.swift:23-32, Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift:259-277, docs/spec/bar-bridge.md:197
- Proposed: When a URL carries a display= item (present but malformed, or not connected), drop the switch and log a notice. Fall back to the focused display only when there is no display= item. Same for the .switchTo event.

## [medium] move-workspace's reply and dry run never say which path runs or what happens to the other display

- Slice: move-workspace-rest; verdict: missed
- Today: The resolver always returns CommandResolution(display: <named display>, isFocusOnly: false) and workspace null. A swap, a switch of a hidden workspace and (after Issue 01) a move all reply changed: true with the same display field. The dry run cannot tell an agent that another display will change, which workspace it will get, or that a workspace will be hidden. SKILL step 4 tells agents that 'The reply's changed and display say what it would do', but for move-workspace they do not.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:96-105 (resolution carries only the named display), docs/spec/cli.md:113-117 (reply fields; 'changed: true for a swap or a switch'), skills/koko/SKILL.md:24 (dry run 'says what it would do'), Sources/KokoPlatform/Engine/Engine+ReadModel.swift:64-71 (koko new already refines the reply from the before/after state), .scratch/workspace-move-swap/issues/01-move-hides-swap-is-explicit.md step 4
- Proposed: Add to the move-workspace and swap reply (dry run included) the list of displays whose shown workspace changes, e.g. `displays: [{display, before, after}]`, or at least an `outcome` of none, switch, move or swap plus the source display and the workspace it gets. The SKILL then tells agents to check it before acting.

## [medium] A move leaves another display's `previous` pointing at the moved workspace, so ⌃⌥⌘B there only jumps the focus (systematic under Issue 01)

- Slice: move-workspace-rest; verdict: missed
- Today: Today: the MacBook shows 3 with previous[MacBook] = 2, and 2 is hidden. `koko move-workspace 2 --display AW` takes the hidden path: switchDesk sets only previous[AW] (Switch.swift:50), so previous[MacBook] is still 2, which the AW now shows. ⌃⌥⌘B on the MacBook runs switchToPrevious, then switchTo(2), which finds 2 on another display and only moves focus to the AW. Nothing switches and no HUD explains it. Issue 01 step 4 makes this certain for every move: previous[from] = moved, and moved is now shown on `to`, so ⌃⌥⌘B on the source display always turns into a focus jump to the destination instead of going back.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:44-52 (switch to a workspace shown elsewhere: focus only; previous set only on the named display), Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:66-69 (switchToPrevious = switchTo(previous)), Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:79-80 (⌃⌥⌘B acts on targetDisplay), docs/spec/switching-and-show-all.md:74 ('⌃⌥⌘B when it is previous' to a workspace another display shows moves no window), .scratch/workspace-move-swap/issues/01-move-hides-swap-is-explicit.md step 4 ('desk.previous[from] = moved')
- Proposed: In the move rule, do not set previous[from] = moved: keep the old previous[from], or clear it so that ⌃⌥⌘B announces nothing to go back to. Also clear any other display's previous that names the workspace just shown on `to`, on the hidden path too. Alternatively, make switchToPrevious refuse with a HUD message ('previous workspace is on <display>') instead of jumping the focus.

## [medium] `koko send` without --window acts on an implicit front window of an implicit focused display

- Slice: send; verdict: confirmed
- Today: 
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:115-130, Sources/KokoCore/Workspace/WorkspaceState.swift:115, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:132-141, Sources/KokoCore/ReadModel/KokoCommand.swift:82-92, skills/koko/SKILL.md:56
- Proposed: Agree with the finder. Require --window on the CLI, or add an explicit `--front` and echo the chosen window key and title in the reply. The hotkey keeps the front-window meaning.

## [medium] Same `send` either hides a window or moves it to another display, depending on where the target is shown

- Slice: send; verdict: confirmed
- Today: 
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Send.swift:102-117, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:55, Sources/KokoCore/Command/CommandResolver.swift:129, Sources/KokoCore/Command/CommandResolver.swift:176-181, docs/spec/cli.md (koko send section, last paragraph), docs/spec/send-and-hotkeys.md (Sending to the workspace another display shows)
- Proposed: As the finder proposes. At least report the landing display in both forms and name the crossing in messages. Better: refuse a crossing, or put it behind an explicit flag.

## [medium] send moves keyboard focus differently per form

- Slice: send; verdict: partly
- Today: Focus-next on the hotkey and bare send is the documented, intended behaviour. The implicit effects are koko's self-activation, and a --window send of the keyboard-holding window, which leaves the keyboard on a parked window and focusedDisplay unchanged.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-40, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:43-56, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:148-165, skills/koko/SKILL.md:56
- Proposed: Keep the hotkey as is. On the CLI, refuse a --window send of the window koko holds as focusedWindow unless a flag says what happens to the keyboard (e.g. --focus-next), and say in the reply when koko activated itself.

## [medium] `koko zone <n>` without --window acts on an implicit display and an implicit window

- Slice: zone; verdict: confirmed
- Today: 
- Evidence: Sources/KokoCore/Workspace/WorkspaceState.swift:115, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:132-141, Sources/KokoCore/Command/CommandResolver.swift:136-148, Sources/KokoCore/ReadModel/KokoCommand.swift:84-88, skills/koko/SKILL.md:56
- Proposed: Require --window, or add --display. Refuse a bare `koko zone <n>` from the CLI with a hint naming both, and always return the acted-on window key. Keep the implicit target for the hotkey only.

## [medium] A late focus report from `koko focus` can switch a display back to the window's workspace, or focus another window, after a later command hid it

- Slice: focus; verdict: missed
- Today: `koko focus` replies, then the dispatcher raises the window and activates its app. macOS then posts kAXFocusedWindowChanged, and LiveObservationTriggers sends `.activated(pid, window)` straight to the engine with scanAskedAt nil. Suppose a request handled in the meantime (for example `koko switch 2` on that display) has already parked the window. The activation then sees a parked window. Branch 2 focuses another shown window of the same app, possibly on another display, and emits a focus effect. Otherwise branch 4 switches the target display to the parked window's workspace, which undoes the switch the user just asked for. The engine guard against this kind of stale read (`isReadBeforeKokoParked`) only covers the scan's activation, not this direct one. The pending-focus drop in EffectDispatcher only helps when the focus has not run yet. The spec says the activation after `koko focus` takes the shown-window branch and that 'No switch, restore or park follows', which holds only while the window is still shown.
- Evidence: Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:103-107 (direct .activated, no scanAskedAt), Sources/KokoPlatform/Engine/Engine.swift:234-241 (send with scanAskedAt nil), Sources/KokoPlatform/Engine/Engine.swift:372,474-482 (isReadBeforeKokoParked needs scanAskedAt), Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:41-56 (branches 2 and 4 for a parked window), Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:54 (focus = raise + activateApp), docs/spec/cli.md 'koko focus moves the keyboard on purpose' ('No switch, restore or park follows')
- Proposed: Apply the same 'read before koko parked' guard to the direct focusChanged activation. The engine already records `parkedByEvent`, so it can drop an `activated` for a window that an event handled after the focus effect was dispatched has parked. The alternative is to drop it for any window parked since the last koko focus effect. Either way, a stale report changes nothing instead of starting a switch. Until then, SKILL.md should say plainly that nothing which hides the focused window may follow `koko focus`.

## [medium] koko template and koko save pick their target by an implicit default: the focused display's workspace, with no workspace named in the command or the reply

- Slice: template-save; verdict: confirmed
- Today: Without --display, both commands act on `focused`, which resolves to state.targetDisplay, and then on whatever workspace that display shows. The command never names a workspace. `template` rewrites that workspace's zones and moves its windows. `save` stores that workspace's zones under a name. The reply carries `display` only and `workspace: null`, so the caller cannot see which workspace was changed or saved. skills/koko/SKILL.md:55 tells agents to always pass --display on two displays, which admits the default can pick the wrong one.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:332-349, Sources/KokoCore/Command/CommandResolver.swift:693-706, Sources/KokoCore/Command/CommandResolver.swift:716-735, Sources/KokoCore/Workspace/WorkspaceState.swift:113, Sources/KokoPlatform/Engine/Engine+Command.swift:35-38, Sources/KokoPlatform/Engine/Engine+ReadModel.swift:65-77,102-105
- Proposed: With 2 or more displays, refuse `template`/`save` without --display (hint lists the display keys, as move-workspace already requires it), and put the target workspace {id,name,number} in the reply and the dry-run reply. A --workspace selector is optional; requiring --display on multi-display alone closes the gap more cheaply.

## [medium] koko template and koko save act on the current display configuration only, and neither the help, SKILL.md nor the reply says so

- Slice: template-save; verdict: missed
- Today: applyTemplate writes only `arrangements[currentConfiguration]`, where currentConfiguration is the set of connected display ids (WorkspaceState.swift:101-103; WorkspaceState+BuildMode.swift:94-98). Every other configuration the workspace remembers (laptop alone, laptop plus external, lid closed) keeps its old layout, placements and seats. `save` reads the same configuration's zones (:24-34). The settings copy of variants is also written for the current configuration only (WorkspaceState+VariantDefinitions.swift:11-20). The help says 'applies a template ... to the workspace a display shows' (KokoCommand.swift:123-125) and SKILL.md:40 says the same. Only the specs mention 'for the current display configuration only' (cli.md:354, build-mode-and-templates.md:87).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState.swift:101-103, Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:24-34,89-98, Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift:10-24, Sources/KokoCore/ReadModel/KokoCommand.swift:123-127, skills/koko/SKILL.md:40, docs/spec/cli.md:354
- Proposed: State the scope in the help text and SKILL.md ('for the current set of displays only'), and add the configuration to the template/save reply, for example a short description of the connected displays. If the owner wants all configurations changed, that would be a separate explicit flag (`--all-configurations`), not the default.

## [medium] `koko new` always takes the keyboard (activates koko) and moves the focused display, even on a display the owner is not using

- Slice: new-workspace; verdict: missed
- Today: createWorkspace goes through switchDesk, which sets focusedDisplay = display (Switch.swift:48) and returns focusEffect(on: display) (:52). A freshly minted workspace has no members, so focusEffect always returns [.activateKoko] (:333-334). The Engine then activates koko (EffectDispatcher.swift:205-206). Every `koko new` therefore pulls the keyboard away from whatever app the owner is typing in, on any display. It also makes the named display the focused one, so the owner's next ⌃⌥⌘ digit, ⌃⌥⌘N, send or zone hotkey acts on the display the agent named.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:48,52,329-335, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:103-108, Sources/KokoPlatform/Engine/EffectDispatcher.swift:205-206, docs/spec/cli.md:300, Sources/KokoCore/ReadModel/KokoCommand.swift:115-121
- Proposed: `koko new` does not activate koko and leaves the focused display alone unless asked, for example with `--focus`, or when the named display is already the focused one. Alternatively, put 'takes the keyboard and makes <display> the focused display' in the help text and SKILL.md, and add a reply `messages` line.

## [medium] ⌃⌥⌘B with a previous that another display now shows turns into 'focus the other display', and the next B then acts on that other display

- Slice: back; verdict: confirmed
- Today: switchToPrevious(on:) only calls switchTo(previous, on: display). When `previous` is a workspace another display shows, switchDesk takes the focus-only branch: no window moves, previous and shown stay as they were, focusedDisplay becomes the OTHER display, and its front window (or koko) is focused. The same event means 'go back' in one state and 'jump to the other monitor' in another. Because previous is not rewritten and the focused display has just changed, the second press is no longer a 'come back' toggle: it runs on the other display and switches THAT display to ITS previous (a real switch that parks windows there). Reachable without the CLI: display A goes ws1 -> ws2 (previous=ws1), display B then switches to ws1; B on A now only moves focus to B, and a second B rewrites display B. Also reachable after a display change (DisplayChange.swift:73).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:44-47, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:66-69, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:79-80, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:25-31, Tests/KokoCoreTests/OtherDisplayWorkspaceTests.swift:36-55, docs/spec/switching-and-show-all.md:58
- Proposed: When previous is shown on another display, B changes nothing and announces it with the existing .announce effect (for example 'Workspace 1 is on <display>'). Focus stays on the current display. To focus the other display, the user switches to that workspace by number or menu row.

## [medium] C cycles from the last tracked focused window, not from the window that has the keyboard, and can pull focus away from an untracked or left-alone window

- Slice: cycle; verdict: partly
- Today: Untracked window has the keyboard: lastFocused and focusedDisplay stay stale and C focuses a tracked window there (confirmed). Left-alone window has the keyboard: it becomes lastFocused and the front window, and C cycles from it (see missed).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:12-17, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:30-42, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:132-141, Sources/KokoCore/Events/WindowCandidate.swift:40, Sources/KokoCore/Workspace/WorkspaceState.swift:115
- Proposed: Use focusedWindow as the front for the whole front-window family (C, ⌃⌥⌘⇧n, ⌃⌥⌘F-n). When it is nil or not a member of the target display's workspace, refuse with a HUD line such as 'No koko window has the keyboard'. Fixing C alone would make it disagree with send and F-n.

## [medium] C acts from a left-alone front window (native fullscreen, ⌘H-hidden, minimized), which send and F-n refuse; from a fullscreen window it takes the user out of the fullscreen Space

- Slice: cycle; verdict: missed
- Today: cycleZone does not go through frontWindow(on:). It checks only that lastFocused has a tracked window (Cycle.swift:13-14). It does not check !isLeftAlone or that the window is shown. A zoned window that goes native fullscreen stays a member and keeps its zone placement, because observation only updates isLeftAlone (Observed.swift:468) and followMove is gated on !isLeftAlone (Observed.swift:495). When the user clicks it or ⌘Tabs to it, activate branch 1 makes it lastFocused (Activated.swift:38-42). Pressing ⌃⌥⌘C from that fullscreen window then emits .focus on its zone-mate: AXRaise plus app activation (AccessibilityElement.swift:114-122). macOS switches away from the fullscreen Space to the desktop Space to show that window. The same applies when the front is a hidden app's or a minimized window that is still lastFocused, for example after focus went to an untracked window. ⌃⌥⌘⇧n and ⌃⌥⌘F-n do nothing in the same state, because frontWindow requires !isLeftAlone and .shown (Send.swift:132-141).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:2-3,13-14, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:132-141 (frontWindow: !isLeftAlone, .shown), Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:38-42, Sources/KokoCore/Events/WindowCandidate.swift:40, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:468,495, docs/spec/send-and-hotkeys.md 'Cycling the windows stacked in a zone' ('as for a send')
- Proposed: Have cycleZone take its front window from frontWindow(on:), so a left-alone or unshown front makes it do nothing, as send and F-n do. Add the case to the spec's 'Nothing happens when ...' list and add a CycleZoneTests row with the front left alone.

## [medium] send/zone without --window act on an implicit "front window" of an implicit display, and the reply never names the window

- Slice: implicit-targets; verdict: partly
- Today: After a relaunch the front window is still the persisted Workspace.lastFocused. Only focusHistory and focusedDisplay are reset (WorkspaceState+Relaunch.swift:51-54). If that member is not shown, send and zone are refused. They do not fall back to the lowest key.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:115-140, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:26-56,132-141, Sources/KokoCore/Workspace/Workspace.swift:22,27, Sources/KokoCore/Command/CommandParser.swift:565-570, Sources/KokoCore/Command/CommandReply.swift:57-69
- Proposed: As proposed: the CLI requires --window <key> or an explicit --front, and the reply (including --dry-run) names the chosen window key.

## [medium] koko switch --display X silently becomes a focus move on another display Y

- Slice: implicit-targets; verdict: confirmed
- Today: If workspace <ws> is shown on some other display Y, the command ignores the --display X the caller named. It moves no window and changes no `shown` entry. It sets focusedDisplay = Y and focuses Y's front member. The reply says `display: Y, focusOnly: true`. A scripted `koko switch 3 --display <external>` therefore leaves the external untouched and takes the keyboard off the agent's own display.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:48-72, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:37-47,57-59, docs/spec/cli.md:89-99, skills/koko/SKILL.md:58-59, .scratch/workspace-move-swap/issues/02-a-hotkey-moves-the-workspace-to-the-next-display.md
- Proposed: CLI: when --display X is given and the workspace is shown on Y, refuse with a hint (move-workspace, swap, or a focus command). Add an explicit focus-to-workspace/display command. The hotkey keeps the owner's ADR-0010 answer.

## [medium] Workspace-scoped CLI commands cannot name their workspace; it is "whatever the display shows"

- Slice: implicit-targets; verdict: confirmed
- Today: These commands take a display, not a workspace, and act on the workspace that display shows right now (applyTarget / seatTarget). `koko template Halves` rewrites the zone layout of the active variant, issuing new zone ids and restoring windows, for whichever workspace the focused display shows. `koko seat Slack 2` records a seat in the variant's layout of that workspace. A workspace shown on no display cannot be addressed at all. The same command text means different workspaces as switches happen.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:694-712, Sources/KokoCore/Command/CommandResolver.swift:329-523, Sources/KokoCore/Command/CommandResolver.swift:577-600
- Proposed: As proposed: --workspace <selector> as the target, with --display only as "the one shown there", and one of the two required. A cheap first step accepts --workspace only for shown workspaces and refuses when it does not match the display.

## [medium] The same outside move of a window is adopted for a free window and silently undone for a zoned one

- Slice: drag-crossing; verdict: confirmed
- Today: For a free window, `followMove` rewrites its free placement to the new frame. The same applies to whatever frame the app settles on after koko's restore (Issue 16): the placement takes it. That is also true when the app resizes itself, and a later app-initiated change follows. For a zoned window, `followMove` finds the placement is `.zone`, does nothing and leaves the placement unchanged. The window stays where the other app put it until the next restore (a switch, a re-assert, a variant change). Then koko moves it back to the zone, with no message. If the app answers wider than the zone, the HUD says 'doesn't fit its zone'. Otherwise nothing is shown.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:486-499, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:539-548, docs/spec/zones-drag-and-snap.md:103
- Proposed: Option B from the finder: a zoned window moved away by another app becomes free at that frame and the HUD says 'Chrome left zone 2'. Or both kinds keep their placement and the outside move is undone at the next restore, with a HUD line when that happens.

## [medium] Menu workspace rows are checkmark toggles that actually run 'switch', which depends on state

- Slice: menu-url-settings; verdict: confirmed
- Today: Each row is a SwiftUI Toggle whose setter ignores the new value and sends `.switchTo(row.id, display: nil)`. Clicking a row checked on the target display re-asserts the desk (puts windows back, focuses nothing). Clicking a row checked on the other display moves only the keyboard focus there and moves no window. An unchecked row replaces the target display's workspace and hides the current one. Any of the three also ends show all, build mode and an open name prompt, even for the workspace already shown.
- Evidence: Sources/KokoSpaces/StatusMenu.swift:35-50, Sources/KokoCore/StatusMenu/StatusMenuModel.swift:88, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:36-53, docs/spec/menu-bar-and-login.md:51
- Proposed: Plain buttons with a state marker. The row of the workspace the target display shows is disabled, or labelled as a re-assert. The row of the other display's workspace is labelled 'Focus <display>'. A click on the current row does not end build mode or show all.

## [medium] koko://switch silently falls back to the focused display when the named display is unknown, and bar pills depend on a mouse-down race

- Slice: menu-url-settings; verdict: confirmed
- Today: SwitchURL.display(in:) returns nil for a missing or malformed key. The core's `connected(display) ?? targetDisplay` treats a key for a display that is not connected as 'none' too. The spec states it: 'A display that is not connected, or a malformed key, falls back to the focused display.' CLI `koko switch --display` refuses it as `no_such_display`. Pills that send no display rely on the mouse-down that focuses the bar's display being handled first. The spec admits that 'the order is not guaranteed'.
- Evidence: Sources/KokoCore/Events/SwitchURL.swift:28-32, Sources/KokoSpaces/AppDelegate.swift:31-43, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:75-78, :157-159, Sources/KokoCore/Command/CommandResolver.swift:734, docs/spec/bar-bridge.md:103, docs/spec/switching-and-show-all.md:34
- Proposed: When a `display` item is present but malformed or not connected, drop the URL and log it, as a bad number is dropped. Only a URL with no `display` item acts on the focused display. The bars send `display` always.

## [medium] Just opening the status menu on a display retargets every later hotkey and `--display focused` to that display

- Slice: menu-url-settings; verdict: missed
- Today: The click that opens the menu is a left mouse-down with no window under it. track(.down) sets focusedDisplay to that display and also desktopClickDisplay, as for a bare-desktop click. A status menu does not activate koko, and the app the user types in emits no new activation. So after a glance at the menu on the external display, closed with Esc or a click outside, the next ⌃⌥⌘2 or `koko send` acts on the external display, while the keyboard is still in a window on the MacBook. desktopClickDisplay also makes later activations that name no tracked window keep the external display focused.
- Evidence: Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-17, Sources/KokoPlatform/Engine/Engine+Rename.swift:4-9 (the menu depends on it), docs/spec/menu-bar-and-login.md:51, docs/spec/switching-and-show-all.md:34-38 (ADR-0010 limitation)
- Proposed: Ignore mouse-downs in the menu-bar strip for the focused display, or restore the previous focused display when the status menu closes without a choice. Give the menu its own explicit target, such as per-display submenus or labels that name the display, instead of borrowing the focus.

## [medium] `koko send` and `koko zone` without `--window` act on a window the CLI cannot name, and the reply never says which

- Slice: cli-contract; verdict: confirmed
- Today: Without `--window`, the target is `state.frontWindow(on: targetDisplay)`, which is `lastFocused` of the focused display's workspace. Neither `focusedDisplay` nor the last-focused window is in the revision key. `koko state` does not print the front window at all. The reply carries only `display` and empty `messages`. With `--window` the keyboard focus is untouched. Without it the same command also refocuses another window (send) or focuses the moved window (zone). So one command name has two focus behaviours depending on an optional flag.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:108-148, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:26-56,132-141, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:12-33, Sources/KokoCore/Workspace/WorkspaceState.swift:20-36,115, Sources/KokoCore/ReadModel/KokoCommand.swift:82-92, skills/koko/SKILL.md:56
- Proposed: As proposed: require `--window` on the CLI, or add an explicit `--front` flag, and put `window: <key>` in the reply so a dry run names the window it would move. The hotkeys keep the front-window meaning.

## [medium] A digit-only workspace or variant name is shadowed by the number selector, and the destructive commands take the number

- Slice: cli-contract; verdict: confirmed
- Today: `rename`, `new --name`, `variant-add` and `variant-rename` accept names such as `7` or `2`. A workspace selector of one digit (1-9) always means the number. A variant selector of digits only always means the 1-based position. Name matching is never tried, and no `ambiguous` is reported. So after `koko variant-add 2`, `koko variant-delete 2 --yes` deletes variant number 2, not the one named '2'. After `koko rename 1 7`, `koko delete 7 --yes` deletes workspace number 7. --help admits 'A variant named with digits only is reached by its number'. SKILL.md says `id:<n>` is the only way to reach an all-digit workspace name, which is wrong for names of 2 or more digits. Those match by name.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:527-546,739-765, Sources/KokoCore/Workspace/Workspace.swift:66-74, Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:117-127, Sources/KokoCore/ReadModel/KokoCommand.swift:144-145, skills/koko/SKILL.md:18
- Proposed: Refuse names that are one digit 1-9, all digits (for variants), or that start with `id:`. Otherwise answer `ambiguous` when a name also matches. Fix SKILL.md:18.

## Low

- A switch takes the keyboard and cannot be asked not to; the CLI caller's own terminal can be parked and left without focus (switch; Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:46,49,52,329-335, docs/spec/switching-and-show-all.md:3,50)
- An explicit `--display focused` silently means the main display when koko has no focused display (switch; Sources/KokoCore/Workspace/WorkspaceState.swift:113-115,121-130, Sources/KokoCore/Command/CommandResolver.swift:716-737)
- A one-digit workspace selector is always a number, so a workspace named '2' cannot be switched by name and `koko switch 2` picks another workspace (switch; Sources/KokoCore/Command/CommandResolver.swift:739-760, Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:122-127)
- Arrow hotkeys name a physical direction but go by main-first reading order (also used by the planned Issue 02 move hotkeys) (move-workspace-rest; Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:10-18, Sources/KokoCore/Workspace/WorkspaceState.swift:95-98, :115)
- move-workspace moves keyboard focus, and can activate koko, as a by-product on every path that changes the desk (move-workspace-rest; Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:47-48, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:48-52, :329-335)
- --display focused (accepted by move-workspace) silently falls back to the main display, and the docs disagree (move-workspace-rest; Sources/KokoCore/Command/CommandResolver.swift:716-737, Sources/KokoCore/Workspace/WorkspaceState.swift:115)
- Front-window send sets the target's lastFocused as a by-product (send; Sources/KokoCore/Workspace/WorkspaceState+Send.swift:35-36, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:43-56)
- Hotkey send is silent when it does nothing, and checks the front window before the workspace (send; Sources/KokoCore/Workspace/WorkspaceState+Send.swift:26-34, Sources/KokoCore/Command/CommandResolver.swift:115-128)
- `send --window` of the source's front window silently clears that workspace's front window, so the next hotkey/bare send/zone there does nothing or is refused (send; Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:50, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:43-56)
- Bare send gives no way to name the source display, and the --display refusal is wrong for the --window form (send; Sources/KokoCore/Command/CommandParser.swift:108-130, Sources/KokoCore/Command/CommandParser.swift:565-569)
- Send re-lays out other windows in accordion zones of the source and target (send; Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:24-25, Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift:55-90)
- A single-digit selector always means the number, so `koko send 3` never reaches a workspace named "3" (send; Sources/KokoCore/Command/CommandResolver.swift:741-765, Sources/KokoCore/Command/CommandResolver.swift:254-269)
- Two flavors of 'put in zone' differ in focus/raise, selected only by --window (zone; Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:17-18, 24-25, 32, Sources/KokoCore/ReadModel/KokoCommand.swift:84-92)
- A zone that already holds windows takes the new one stacked, silently (zone; Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:69-87, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:24-26)
- koko focus silently re-targets the focused display and the front window that every implicit-target command uses, and it does so after the reply (focus; Sources/KokoCore/Command/CommandResolver.swift:211-224, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:35-40,66-69,80-89)
- A `koko focus` that replied success is silently dropped by any later restore, park or focus (focus; Sources/KokoPlatform/Engine/EffectDispatcher.swift:9-17 (coalescing: newer restore/park replaces pending effects of the window, focus included; only the latest focus across lanes), Sources/KokoCore/ReadModel/KokoCommand.swift:89-101 (--window 'moves no keyboard focus'; focus help says nothing about being dropped))
- koko save --overwrite creates a new template when the name is free, so one flag means either replace or create depending on state (template-save; Sources/KokoCore/Command/CommandResolver.swift:571-600, Tests/KokoPlatformTests/EngineRequestTests.swift:1356-1390)
- A template apply also rewrites the settings.json copy of the workspace's variants, without the reply or the help saying so (template-save; Sources/KokoPlatform/Engine/Engine.swift:403, Sources/KokoPlatform/Engine/Engine+Variants.swift:4-17)
- A left-alone window gets the new zone silently and jumps there on a later, unrelated switch (template-save; Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:100-114, Sources/KokoCore/Workspace/Arrangement.swift:52-58)
- `variant-add` also makes the copy the active variant (variants; Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:228-238, Sources/KokoCore/Workspace/Workspace.swift:33-36)
- Variant selector is positional, and a digits-only name is unreachable by name (variants; Sources/KokoCore/Command/CommandResolver.swift:530-546, Sources/KokoCore/Workspace/Workspace.swift:68-75)
- Applying a variant writes into that variant's stored arrangement as a by-product (variants; Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:45-84, Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:104-170)
- A relaunch silently switches every workspace back to its first variant and rearranges the shown ones (variants; Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:34-38,89-96, docs/spec/build-mode-and-templates.md:118,210)
- New workspace goes to an implicit display, and `koko new` falls back to another display without saying so (new-workspace; Sources/KokoCore/Command/CommandResolver.swift:310-321,716-736, Sources/KokoCore/Workspace/WorkspaceState.swift:113)
- No feedback when ⌃⌥⌘N is ignored, or when the new workspace has no number (new-workspace; Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:82,115-116, Sources/KokoCore/StatusMenu/StatusMenuModel.swift:59,89,104)
- Too many by-products rewrite or erase `previous`, so ⌃⌥⌘B goes somewhere the user did not last leave (back; Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:139-158, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:67,78)
- ⌃⌥⌘B does nothing and says nothing when there is no previous, and acts on an implicitly chosen display (back; Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:66-68, Sources/KokoCore/Events/Effect.swift:22)
- Deleting the workspace Cancel would return to is refused with a wrong reason (back; Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:10-18, Sources/KokoCore/Command/CommandResolver.swift:290-291)
- C does nothing and says nothing when there is nothing to cycle, unlike F-n, which announces 'No zone n' (cycle; Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:17,27, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:14-15)
- The focus after a display change goes to the main display's workspace (display-changes; Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:59,194-203, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:329-335)
- (Adjacent to the slice) A relaunch puts every workspace back on its first variant (display-changes; Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:31-38,86-95)
- The target display is hidden state with a silent main-display fallback, and `koko state` calls the fallback "focusedDisplay" (implicit-targets; Sources/KokoCore/ReadModel/ReadModel.swift:276, Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:54)
- koko://switch with a display that is not connected silently switches the focused display instead (implicit-targets; Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:75-78,96,157, Sources/KokoCore/Events/SwitchURL.swift:23-33)
- A parked window moved onto a display is thrown back to its corner with no message, and past 3 re-parks in a minute it is left visible yet still counted as parked (drag-crossing; Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:470-479, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:313-317)
- Menu items that act on 'this workspace' do not name which one, or which display (menu-url-settings; Sources/KokoPlatform/Engine/Engine+Rename.swift:10-14, Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:51)
- Refusals are silent in Add App…, Launch at login, hotkey registration and typed number fields (menu-url-settings; Sources/KokoSpaces/SettingsWindowView.swift:257-261, Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:46-59)
- Turning the focus border off discards its colour at the next quit (menu-url-settings; Sources/KokoSpaces/SettingsWindowView.swift:315-333, Sources/KokoPlatform/Engine/Engine+Settings.swift:6-9)
- Confirmation alerts activate koko and leave it active, so the user's app loses the keyboard even on Cancel (menu-url-settings; Sources/KokoSpaces/DeleteConfirmation.swift:19-21, Sources/KokoSpaces/TemplateOverwriteConfirmation.swift:16-17)
- A repeated value flag silently takes the last value (`--display A --display B`, `--window 41 --window 57`) (cli-contract; Sources/KokoCore/Command/CommandParser.swift:569-607)
- `-h`/`--help` anywhere among a mutation's arguments, even as a flag value, prints the help and exits 0, ignoring `--json` (cli-contract; Sources/KokoCore/Command/CommandParser.swift:67,88,107,133,164,178,248,391,547-551, skills/koko/SKILL.md:79)
