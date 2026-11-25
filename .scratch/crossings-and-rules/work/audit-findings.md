# Audit findings: crossings-and-rules
Generated from `.scratch/workspace-move-swap/work/audit-implicit-effects.raw.json` (2026-11-24: 20 Sonnet finders, each checked by an Opus verifier; refuted findings dropped, verdict shown). Grouped by keyword, so a few findings may belong to a neighbouring feature. 1 high, 18 medium, 22 low.

## [high] A window moved onto another display by any app or by macOS silently changes workspace, and its old placements are erased in every variant

- Slice: drag-crossing; verdict: confirmed
- Today: The next settled observation that sees a shown window centred on a display other than `TrackedWindow.display` calls `cross`. `cross` calls `moveMember`, which removes the member from its workspace and calls `forgetPlacements`. That clears the member's placements in every variant and every display configuration. It also clears `lastFocused`, runs `reseat` (the app's seat in the old workspace is moved or dropped), and gives the window a free placement at the observed frame in the workspace shown there. If the window was focused, `focusedDisplay` moves to the destination. Nothing is shown to the user. The window just obeys the other display's workspace from then on.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:270-273, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:505-524, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:44-56, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:70-91, Sources/KokoCore/Workspace/Workspace.swift:56-62, docs/adr/0010-a-workspace-per-display.md:21
- Proposed: As the finder proposes. As a minimum: moveMember keeps the source's placements in the non-active variants and configurations. Each crossing announces 'Chrome moved to Workspace 2' on the HUD.

## [medium] `koko variant-delete` (and `variant`, `variant-rename`) targets the focused display's workspace by default, and the reply does not name the workspace

- Slice: variants; verdict: missed
- Today: The display selector defaults to 'focused' (CommandResolver.swift:720-723), which is `targetDisplay` = focusedDisplay, else the main display (WorkspaceState.swift:115). When an agent runs koko from a terminal, the focused display is usually the terminal's, not the workspace the owner talked about. Variant numbers 1-2 exist in most workspaces, so `koko variant-delete 2 --yes` deletes 'variant 2' of whichever workspace that display shows. The reply carries `display` but `workspace` is null (cli.md:425), so the reply never says which workspace lost a variant. `--if-rev` does not help, because the revision is desk-wide and the target is still resolved from focus. `move-workspace` requires `--display` (SKILL.md:55), but this destructive command does not.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:430-453,694-707,716-724, Sources/KokoCore/Workspace/WorkspaceState.swift:115, docs/spec/cli.md:402,425, skills/koko/SKILL.md:55,61
- Proposed: Require `--display` (or a `--workspace` selector) for `variant-delete` when more than one display is connected, as `move-workspace` does. Put the workspace (id, number, name) in the reply of every variant command.

## [medium] New workspace gets the lowest free number, and the number brings its app rules and preferred display with it

- Slice: new-workspace; verdict: partly
- Today: Rules keyed by a workspace number are dormant while no workspace has that number, by design. `koko new` or ⌃⌥⌘N that takes a freed number wakes them silently: right away for `koko new`, and once build mode ends for ⌃⌥⌘N. Only a ruled app's new windows are affected. A preferred display alone has no effect.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:114-116, Sources/KokoCore/Settings/AppRule.swift:4-6, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:9-13,49-51, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:43-81, docs/spec/windows-come-and-go.md:19,28, docs/spec/cli.md:507
- Proposed: When a new workspace takes a number that has rules or a preference, say so in the reply `messages` of `koko new` and in the HUD for ⌃⌥⌘N (for example 'Workspace 3 has app rules: Mail; preferred display: AW2724HF'). The other options are cleaning rules on delete or keying rules by id, but both contradict the Settings window's ability to name a future number.

## [medium] delete merges the deleted workspace's windows into a workspace the user never named; the destination is rule-picked or focus-picked

- Slice: rename-delete; verdict: partly
- Today: The behaviour is as the finder describes, except that `koko delete --help` does mention that the windows move to the workspace named in messages. During show all, deleting a hidden workspace also moves its windows from another display onto the delete's display, and those windows were already on screen.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:12-22, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:49-61, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:73-74,86-94, Sources/KokoCore/Command/CommandResolver.swift:277-297, Sources/KokoCore/Command/CommandResolver.swift:715-736 (display nil -> focused -> targetDisplay), Sources/KokoCore/ReadModel/KokoCommand.swift:106-110
- Proposed: Require `--windows-to <ws>` whenever the workspace has members. Refuse with the current rule's pick as the first choice. Also require `--display` explicitly for a hidden workspace, because that is the display where its windows come on screen. Make the alert a choice of destination, preselected.

## [medium] The planned move rule makes ⌃⌥⌘B on the source display always a focus jump to the destination display

- Slice: back; verdict: missed
- Today: Issue 01 step 4 sets `desk.previous[from] = moved`. After the move, `moved` is shown on `to`. So the first ⌃⌥⌘B on the source display (for example the MacBook after moving 3 to the AW) never brings 3 back. It hits switchDesk's other-display branch (Switch.swift:44-47): focus jumps to the AW and 3's front window gets the keyboard. A second B then runs on the AW and switches it to previous[AW] = the workspace the move hid. That is an implicit undo of half the move, and it parks windows on the AW.
- Evidence: .scratch/workspace-move-swap/issues/01-move-hides-swap-is-explicit.md:20, .scratch/workspace-move-swap/issues/01-move-hides-swap-is-explicit.md:36, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:44-47
- Proposed: Before Issue 01 starts, decide what previous[from] should be. Options: leave it as it was, so B on the MacBook toggles its own earlier history; set it to nil; or, if finding 1's refusal is adopted, keep `moved` and have B refuse with 'Workspace 3 is on <AW>'. Add a test for B on `from` right after a move.

## [medium] A ruled app's new window switches a display the user never named, chosen by a preferred-then-focused fallback

- Slice: app-rules; verdict: partly
- Today: When a ruled app opens a window and no display shows the rule's workspace, followAppRules picks the display to switch: the workspace's preferred display if set and connected, else targetDisplay (focused display, else main). It then calls switchDesk on it, so that display's current workspace is parked and replaced. With a preferred display, the switched display can be neither the one the window opened on nor the one the user works on. The new window is also restored onto that display, so it crosses displays as a by-product.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:47-52,76, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:36-53, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:307, docs/adr/0011-a-workspace-may-prefer-a-display.md (Decision, Consequences), docs/spec/windows-come-and-go.md:21, Tests/KokoCoreTests/AppRulesTests.swift:215,237
- Proposed: Keep the switch, but have the rule carry its display (or 'focused') explicitly and drop the silent fallback when a stored preferred display is not connected: in that case park the window and show a HUD line instead of switching the focused display.

## [medium] A ruled window steals the keyboard and the rule has no way to say 'join without taking focus'; help and SKILL.md describe only 'join a workspace'

- Slice: app-rules; verdict: confirmed
- Today: The decider window gets markFocused plus a focus effect (or focusEffect(on: target) when the target already showed the workspace), so keyboard focus moves to the new window. The user may be typing in another app at that moment. The help says 'koko rule-set makes the new windows of an app join a workspace'. SKILL.md says 'make the app's new windows join a workspace, or stop'. Neither mentions that a display switches, windows park or the keyboard moves. The cli.md line 'A rule moves no open window and focuses nothing' reads as a property of the rule, but it describes only the rule-set command itself.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:74-78, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:45,48, Sources/KokoCore/ReadModel/KokoCommand.swift:159-170, skills/koko/SKILL.md:47-48, docs/spec/cli.md:542
- Proposed: Rewrite the rule-set help, SKILL.md and cli.md:542 to say that a new window of the ruled app switches a display, parks what it showed and takes the keyboard. Optionally have rule-set's reply carry that as a message line, as seat's reply already does.

## [medium] Rules and preferred displays are kept by workspace number, so delete then new silently hands a rule to a different workspace, and a dangling rule is invisible

- Slice: app-rules; verdict: confirmed
- Today: rule-set and prefer refuse a number no workspace has, but deleting a workspace removes nothing from appRules or preferredDisplays (no rule handling in the delete path). A freed number is reused: 'A new workspace takes the lowest free number'. After deleting workspace 3 and creating any new workspace, the old Slack rule now brings Slack windows into the new workspace and switches a display to it. While no workspace 3 exists, the rule silently does nothing: the window joins where it opened, 'with no HUD'. koko rules lists the rule with no sign of whether it resolves. The delete and new replies carry no message about rules.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Delete.swift, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15, Sources/KokoCore/Command/CommandResolver.swift:603-622, Sources/KokoPlatform/Engine/Engine+Settings.swift:53-67, docs/spec/cli.md:507,744, docs/spec/windows-come-and-go.md:28
- Proposed: Delete's reply names the rules and preferences that point at the freed number, or delete takes --drop-rules or --keep-rules. new also warns when the number it takes has rules waiting. koko rules adds the workspace name, or null when the rule is dangling.

## [medium] A tab torn out of a ruled browser is moved away from where the user dropped it and switches a display

- Slice: app-rules; verdict: missed
- Today: While the button is down, newcomers wait (Observed.swift:286). On the first scan with the button up, the torn-out window is a newcomer like any other, so ruledWorkspace moves it to the rule's workspace and followAppRules switches a display to it (or moves it to the display that shows it), parks that display's windows and takes the keyboard. The spec calls this a known limitation.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:283-307, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15,44-79, docs/spec/windows-come-and-go.md:30
- Proposed: A newcomer first seen while the left button was down joins the workspace shown where it was dropped, with no rule or seat route applied. A rule applies only to windows that appear without a drag.

## [medium] Replug takes a workspace back from a display the user switched there

- Slice: display-changes; verdict: partly
- Today: On replug, the stolen workspace's windows are restored on the returning display, not parked. The victim display shows its hidden `previous` (else the lowest empty hidden workspace, else a minted one), and its `previous` becomes the stolen workspace. The focus stays on the focused window, which has moved to the other display, and no focus effect runs. The returning claim has no time limit.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:15-35, Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:194-203, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:79, docs/adr/0010-a-workspace-per-display.md (Decision, bullet 8), docs/spec/displays.md (Plugging a display back in), Tests/KokoCoreTests/DisplayAssignmentTests.swift:99-114
- Proposed: Give the workspace back only when the survivor holds it through the automatic unplug takeover and the user has not switched there since. Otherwise keep it where the user put it and give the returning display its `previous`, an empty workspace or a minted one. Optionally let `returning` lapse once the user explicitly shows that workspace elsewhere.

## [medium] Unplug: an empty survivor takes the lost workspace, a non-empty one hides it, and the survivor's `previous` is overwritten

- Slice: display-changes; verdict: confirmed
- Today: 
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:62-78,123-126, docs/adr/0010-a-workspace-per-display.md (Decision, bullet 7; Owner answers, lid close), docs/spec/displays.md (Unplugging, or closing the lid), Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift (the twin case and the lid close cases)
- Proposed: Either make every unplug hide the lost workspace and require an explicit `koko switch`, or keep the takeover and announce it in the HUD without recording `previous` (see the flap item under missed). At least skip workspaces that have a name or a set-up layout.

## [medium] koko delete: --display (default focused) decides which workspace receives the windows, and --yes skips the alert that named it

- Slice: implicit-targets; verdict: confirmed
- Today: --display picks the destination only for a hidden workspace. For a shown workspace it only decides whether focus moves (shown on --display: yes; on another display: no). During show all it also decides which display the hidden workspace's windows are pulled onto.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:12-22,43-94, Sources/KokoCore/Command/CommandResolver.swift:277-298, docs/spec/cli.md:262-270
- Proposed: As proposed: `--into <workspace>` is required when the workspace has members, and --display is dropped from delete. Without that, at least require --dry-run output or a reply field naming the destination and whether focus moved.

## [medium] Events that switch a display for you pick the display by focus, and by three different rules

- Slice: implicit-targets; verdict: partly
- Today: Activation of a window of a hidden workspace (branch 4) and a left-alone comeback switch targetDisplay to that window's workspace, which hides the workspace that display was showing and parks its windows. The same trigger can come from a program (`open -a`, an AppleScript activate, a notification click), not only from the user. A ruled app's new window uses another rule: the display already showing the workspace, else its preferredDisplays entry, else targetDisplay. branch 4 and comebacks never consult the preferred display, and a window's last display is ignored.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:51-56, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:370-398, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:44-52, docs/adr/0011-a-workspace-may-prefer-a-display.md:12-19
- Proposed: Raise it with the owner as a revisit of ADR-0010/0011, not as a bug. The option is a setting to leave the window parked and announce it on the HUD. Unifying the display rule would reverse ADR-0011 line 14 and needs an owner decision.

## [medium] App rules and preferred displays outlive `koko delete` and are silently inherited by the next new workspace

- Slice: implicit-targets; verdict: missed
- Today: Rules and preferred displays are kept by workspace number (ADR-0011, cli.md:527). The delete rule and the Engine's delete path never touch settings.appRules or preferredDisplays. mintWorkspace gives a new workspace the lowest free number. Suppose Slack has a rule to workspace 3 with a preferred external display, and the owner deletes 3. The next `koko new` (or ⌃⌥⌘N) creates a new workspace 3. Slack's next window then joins it, and the external switches to it (followAppRules).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:43-83 (no rule cleanup), Sources/KokoPlatform/Engine/Engine+ReadModel.swift:57-60 (delete path, settings untouched), Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:110-123 (mintWorkspace: lowest free number), Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15,44-52, docs/spec/cli.md:507,527, docs/adr/0011-a-workspace-may-prefer-a-display.md:11
- Proposed: Keep the keying by number (ADR-0011). `koko delete` names the rules and preference that still point at the number in `messages` ("Rules still send com.tinyspeck.slackmacgap to workspace 3"). Or it requires --keep-rules / --drop-rules when any exist. `koko new` reports inherited rules in its reply.

## [medium] An app rule (Settings > Apps, 'Add App…') makes every new window of that app switch a display and take the keyboard

- Slice: menu-url-settings; verdict: confirmed
- Today: When another display already shows N there is no switch: the window is restored onto that display, so it moves across displays, and takes the keyboard. Only when N is hidden does a display (preferred, else focused, else main) switch to N and park what it showed.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:47-52, :71-78, Sources/KokoSpaces/SettingsWindowView.swift:257-261, Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:148, :157-158, docs/spec/windows-come-and-go.md:21-23
- Proposed: As the finder proposes: by default the window joins N and parks, and a separate 'and show it' flag on the rule (a Settings column, `rule-set --show`) does the switch. 'Add App…' asks for the number.

## [medium] 'New Workspace' (menu row and its hotkey) is four operations in one, and cancelling it deletes

- Slice: menu-url-settings; verdict: partly
- Today: Esc goes to the prompt while it is open. The global Esc grab starts only after Create, when the panel shows. From show all, the new workspace also re-parks every hidden workspace's windows (comment at :75-76).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:81-92, :103-108, :139-166, Sources/KokoCore/StatusMenu/StatusMenuModel.swift:89, Sources/KokoSpaces/NamePromptView.swift:95, :106, :124-127, docs/spec/workspaces.md:35-43
- Proposed: Have 'New Workspace' create and show only, as `koko new` does, and keep 'Arrange This Workspace' as the separate step. Or rename the fused item 'New Workspace and Arrange…'. This needs an owner decision because the hotkey's meaning changes.

## [medium] Deleting a workspace leaves its app rules and preferred display on its number, and the next New Workspace inherits them

- Slice: menu-url-settings; verdict: missed
- Today: App rules and preferred displays are keyed by workspace NUMBER in settings (AppRule, preferredDisplays). delete() removes the workspace but never touches settings.appRules or settings.preferredDisplays. mintWorkspace gives a new workspace the lowest free number. So delete '2 · Code' (Chrome ruled to 2, 2 preferring the external display), then New Workspace, and the fresh empty 'Workspace 2' silently receives Code's rules: the next Chrome window joins it and switches the external display to it. Before that, the Apps page shows the rule as 'Workspace 2' (a number no workspace has), and the rule does nothing (ruledWorkspace needs a workspace with that number) until any workspace takes the number again. Variants are not inherited, since settings.variants is rewritten from the live workspaces.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:43-81 (no rule or preferred-display change), Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:114-126 (mintWorkspace takes the lowest free number), Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15 (a rule needs a workspace with its number), Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:49 (preferredDisplays by number), Sources/KokoPlatform/Engine/Engine+Settings.swift:53-69, Sources/KokoSpaces/SettingsWindowView.swift:213-223 (picker lists 1-9 whether or not the workspace exists)
- Proposed: On delete, either remove the deleted number's rules and preferred display, saying so in the alert ('Chrome's rule is removed'), or keep them and mark them 'no workspace' on the Apps page, with New Workspace refusing to reuse a number that still has rules unless asked. The Apps page marks a rule whose number no workspace has.

## [medium] Omitted `--display` silently means 'the focused display', which `--if-rev` cannot guard, and `delete` decides where windows land from it

- Slice: cli-contract; verdict: partly
- Today: Every delete reply, real or dry run, carries the destination workspace's name in `messages`. Only the deletion of a hidden workspace depends on `--display`, which sets where its windows are restored. For a shown workspace the destination comes from the display that shows it.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:277-297,716-737, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:12-22,64-77, Sources/KokoCore/ReadModel/KokoCommand.swift:106-108, skills/koko/SKILL.md:42,55
- Proposed: With two or more displays connected, refuse a missing `--display` (`--display focused` stays allowed). Add the destination display to the delete message, and describe the destination in SKILL.md. `--into` is optional extra work.

## [medium] `rule-set` and `prefer` are documented as 'join a workspace', but the first matching window later switches a display and takes the keyboard

- Slice: cli-contract; verdict: partly
- Today: A ruled app's new window joins the rule's workspace, then `followAppRules` calls `switchDesk` on a target display. That display is the one that already shows it, else the preferred display, else the focused display. So the owner's current workspace on that display is hidden and its windows are parked, and the keyboard moves. --help says 'makes the new windows of an app join a workspace'. SKILL.md says 'make the app's new windows join a workspace, or stop'. The cli spec says a rule 'focuses nothing'. The switch is described only in windows-come-and-go.md.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15,44-79, Sources/KokoCore/ReadModel/KokoCommand.swift:159-169, skills/koko/SKILL.md:47-48,66,68, docs/spec/cli.md:542
- Proposed: Document the follow switch and the order of target displays in --help, SKILL.md and a `rule-set` reply message. A `--follow/--no-follow` choice is the larger option.

## Low

- Issue 01's source-display fallback reuses any empty hidden workspace, with its name, layout and preferred display, not 'as if made by new workspace' (move-workspace-rest; .scratch/workspace-move-swap/spec.md (owner decision: 'an empty workspace, as if made by new workspace'), .scratch/workspace-move-swap/issues/01-move-hides-swap-is-explicit.md step 4)
- delete leaves rules and preferred displays keyed by number, and the next new workspace silently re-binds them (rename-delete; Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-14,47-52, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:114-116)
- Deleting while a display is unplugged removes its returning workspace; on reconnect koko silently mints a new workspace, which inherits the number's rules (rename-delete; Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:13,78-79, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:12-35)
- koko delete of the workspace the focused display shows moves the keyboard away from the terminal, and the help and SKILL.md do not say so (rename-delete; Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:65-72, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:48-52)
- The delete alert's Delete button silently does nothing when the desk changed while the alert was open (rename-delete; Sources/KokoSpaces/DeleteConfirmation.swift:20-21, Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift:45-50)
- `previous` silently picks the destination of delete and Cancel, and is invisible to koko state; there is no explicit CLI equivalent of ⌃⌥⌘B (back; Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:12-22, Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift:27-44)
- C records the new front window before macOS confirms the focus, so a failed raise leaves koko's bookkeeping pointing at a window that never came forward (cycle; Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:29, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:148-164)
- With several ruled windows in one scan only the last decides; the others are parked or moved with no word (app-rules; Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:45,55-69, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:289-307)
- The same rule picks a different display when a window comes back from being left alone than when a new window opens (app-rules; Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:392-398, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:45-52)
- rule-set overwrites the app's existing rule and accepts an id that may never match, and the reply says only changed:true (app-rules; Sources/KokoCore/Settings/AppRule.swift:19-30,37-42, Sources/KokoCore/Command/CommandResolver.swift:608-622,679-690)
- 'prefer' reads as a general workspace-display preference but does nothing except steer ruled windows' switches (app-rules; Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:49-51, Sources/KokoCore/ReadModel/KokoCommand.swift:164-165)
- A ruled window overwrites the switched display's ⌃⌥⌘B memory (app-rules; Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:50,62-69, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:76)
- Replug or relaunch mints workspaces as a by-product (display-changes; Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:33,45-48, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:114-126)
- A flap (unplug then replug) leaves the MacBook's ⌃⌥⌘B pointing at the workspace now on the other display (display-changes; Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:70-75, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:25-31)
- After a replug steal the focused display stays the old display while the keyboard's window moved to the replugged one (display-changes; Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:18-22, Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:59,194-203)
- A newly plugged display can be given another absent display's returning workspace, which is later taken back from it (display-changes; Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:15-22,33,39-48, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:26,49)
- Any mouse-down, even on a window koko does not track or on the bare desktop, retargets the hotkeys and CLI default display; a crossing retargets it again (drag-crossing; Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-18, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:87-90)
- koko moves and shortens any window another app or the user places with its top in the bar band, and rewrites its free placement (drag-crossing; Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:310-311, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:343-366)
- A crossing ignores the app's rule: a ruled app's window dragged or moved to the other display silently leaves its rule's workspace while the rule stays (drag-crossing; Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:70-91, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:88-102)
- Delete (menu submenu and panel button) picks the destination of the windows itself and may switch the other display (menu-url-settings; Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:12-22, :64-77, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:39-43)
- `koko state` silently falls back to a stale file, with exit 0 and valid JSON, when koko is not running (cli-contract; Sources/KokoCore/ReadModel/KokoCommand.swift:48-56,199-220, Sources/KokoCore/Command/CommandParser.swift:54-57)
- `rule-set` and `prefer` replace an existing value silently, while `save` needs `--overwrite` for the same situation (cli-contract; Sources/KokoCore/Command/CommandResolver.swift:571-601,608-660, docs/spec/cli.md:532,538)
