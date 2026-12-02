# core-viewmodels: logging audit

Slice: the eight view-model files of KokoCore. They are pure projections of `WorkspaceState` / settings, built again on every observation. None of them can log (no `os` import), and none of them mutates anything. So the useful logs are at the platform and app callers that decide what to do with a nil or a refusal. Those callers are named per gap.

## 1. Files read (all in full)

| File | Lines |
|---|---|
| Sources/KokoCore/BuildMode/BuildModePanelModel.swift | 104 |
| Sources/KokoCore/NamePrompt/NamePromptModel.swift | 89 |
| Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift | 50 |
| Sources/KokoCore/SettingsWindow/AppVersion.swift | 41 |
| Sources/KokoCore/SettingsWindow/LoginItemStatus.swift | 12 |
| Sources/KokoCore/SettingsWindow/NameDraft.swift | 34 |
| Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift | 808 |
| Sources/KokoCore/StatusMenu/StatusMenuModel.swift | 318 |
| Total | 1456 |

I also read the callers that act on these models, to place the proposed logs: `Sources/KokoSpaces/DeleteConfirmation.swift`, `NamePromptController.swift`, `BuildModePanelController.swift`, `WorkspacesPageView.swift` (`perform`, `prefer`, `NameField`), `KokoSpacesApp.swift`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift` (`wanted`), `Engine+Rename.swift`, `Engine+Variants.swift` (`closePrompts`), `LoginItem/LaunchAtLogin.swift`, `LiveLoginItemService.swift`, and `WorkspaceState+Delete.swift`.

## 2. Existing logs

| file:line | category | level | public / private | reaches day file? | problem |
|---|---|---|---|---|---|
| (none) | - | - | - | - | The eight files contain no log call and cannot have one (KokoCore has no `os` import, ADR 0002). |

Adjacent logs in the callers of this slice (outside it, listed because they bear on the gaps):

| file:line | category | level | text | day file? | problem |
|---|---|---|---|---|---|
| Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:54 | login-item | error | `register failed: <localizedDescription>` / `unregister failed: ...` (all public) | no | There is no error code or domain. Only failures are logged: a successful register/unregister and every status transition are not. The error never reaches the day file. |
| Sources/KokoSpaces/KokoSpacesApp.swift:111 | app | notice | `launched` | no | No version, build, commit or bundle-vs-`swift run` marker. After the fact, a log line cannot be tied to a build. |
| Sources/KokoSpaces/KokoSpacesApp.swift:96 | app | notice | `another copy asked koko to show itself` | no | Fine. |
| Sources/KokoSpaces/KokoSpacesApp.swift:~108 | app | notice | `quit from the menu` | no | Fine. |

## 3. Gaps

Conventions. "Who logs" is the platform/app caller. "Day file" means the line should go through `EventLog` (categories `events` or `socket`, .notice or above, public part only). Everything the Engine already logs per event is left alone. Names a user typed, window titles and bundle ids stay in the private part.

### P1

#### core-viewmodels-01 AppVersion: the build identity is never logged
- file:line: AppVersion.swift:28, 34-39 (`text`, `wireText`). Caller: KokoSpacesApp.swift:101, 111.
- Symbol: `AppVersion.wireText` / `AppVersion(infoDictionary:)`.
- Silent today: every missing Info.plist key becomes nil. `wireText` is nil for a `swift run` build, and `shortVersion` falls back to `"unknown"` (line 37, 39). The app logs `launched` with no version. The socket `app` value is derived from it, and a CLI/app mismatch is only reported to the CLI user.
- Undiagnosable bug: a day file from a user or CI run where "the switch bug" happens. You cannot tell which build wrote it, or whether it was a bundle or a bare `swift run` binary (a different login item and TCC identity). Version drift between koko and the CLI is not visible either.
- Proposed line: category `app`, `.notice`: `launched version=\(wire, .public) short=\(short ?? "none", .public) build=\(build ?? "none", .public) commit=\(commit ?? "none", .public) bundled=\(isBundled, .public)`. No private part. When `wireText == nil` use `.error` and the text `launched without bundle metadata (swift run?)`.
- Who logs: the app at KokoSpacesApp.swift:111. Data comes from `AppVersion` fields (all public). Also write it as the first `events` line of the day file through `EventLog` so the file starts with its build.
- Day file: yes. Volume: once per launch. Priority P1.

#### core-viewmodels-02 DeleteConfirmationModel.isCurrent: a confirmed Delete is dropped without a trace
- file:line: DeleteConfirmationModel.swift:47-49 `isCurrent(in:)`. Caller: DeleteConfirmation.swift:23.
- Silent today: the user clicks Delete and `guard ... model.isCurrent(in:) else { return }` returns. There is no event, no log and no feedback. `isCurrent` is false when ANY display's shown workspace changed (`state.desk.shown == shown`), or when the destination changed, or the workspace is gone.
- Undiagnosable bug: "I clicked Delete and nothing happened." The Engine line shows nothing because no event was sent. You cannot tell whether a hotkey switch landed while the alert was open, or the destination moved.
- Proposed line: have the core return a reason, e.g. `enum Staleness { case current, shownChanged, destinationChanged(now: WorkspaceID?), workspaceGone }` from a new `staleness(in:)`, keeping `isCurrent` as `== .current`. The caller logs `delete confirmation stale workspace=\(id, .public) display=\(key, .public) reason=\(reason, .public) destinationWas=\(id) destinationNow=\(id|none)`. Category `events` through `EventLog`, `.notice`. Private: the workspace name.
- Day file: yes. Volume: rare (user action). Priority P1.

#### core-viewmodels-03 DeleteConfirmationModel init? nil: the alert never opens, with no reason
- file:line: DeleteConfirmationModel.swift:21 (`guard let display = state.targetDisplay`), 27-30 (`deleteDestination`, `deleted`, `target` lookups). Caller: DeleteConfirmation.swift:14. Also SettingsWindowModel.swift:745 (`canDelete`) and StatusMenuModel.swift:300, BuildModePanelModel.swift:87.
- Silent today: `guard let model = ... else { return }`. The model is nil when `targetDisplay` is nil (no focused or main display), or `deleteDestination` is nil. The core's own doc lists the causes: workspaces <= displays (OQ-5), unknown workspace, the display shows nothing, the build display's `previous` while the name prompt is open, or "the only hidden workspace left for another display". The same nil drives the disabled `Delete…` rows, which show no reason.
- Undiagnosable bug: "Delete does nothing / the button is greyed out" on a Mac with 3 displays and 4 workspaces. Which of the five rules refused is unknown.
- Proposed line: add a pure `WorkspaceState.deleteRefusal(of:on:) -> DeleteRefusal?` (cases `noDisplay`, `notEnoughWorkspaces(workspaces: Int, displays: Int)`, `unknownWorkspace`, `displayShowsNothing`, `protectedCancelDestination`, `noHiddenWorkspace`). `deleteDestination` and the reducer's `delete` guard (WorkspaceState+Delete.swift:60) use it. The caller logs `delete not offered workspace=\(id, .public) display=\(key, .public) reason=\(reason, .public) workspaces=\(n, .public) displays=\(m, .public)` (category `events`, `.notice`). The Settings and menu `canDelete` can use the same reason as `disabledReason` help text.
- Day file: yes. Volume: rare. Priority P1.
- Note: the same refusal in the reducer (`delete` returns `[]`) shows in the Engine line only as `effects 0`. See the cross-cutting note.

#### core-viewmodels-04 NamePromptModel nil while an Engine prompt flag is set: the prompt never shows and the flag stays
- file:line: NamePromptModel.swift:63 (`renaming` not among the workspaces, falls through to the next prompt), 66-72 (`build.flatMap { state.desk.shown[$0] }` nil), 76 (`guard let workspace ... , let display`), 83 (`renamingVariant` index out of range). Callers: NamePromptController.swift:38-47, HotkeyService.swift:86 (`wanted`).
- Silent today: the model is a pure `init?`. If the Engine says "naming a template/variant" or "renaming" but the target workspace or display is gone, the model is nil and the panel is just hidden. Nothing clears `renaming` / `isNamingTemplate` / `isNamingVariant` / `renamingVariant` (`closePrompts` is only called from open paths). `HotkeyService.wanted` treats nil as "no prompt", so the build-mode bindings stay on while the flag is set. Line 63 also falls through silently to a lower-priority prompt when the workspace being renamed disappeared.
- Undiagnosable bug: "I pressed Rename… and no panel appeared", or a prompt that appears later out of nowhere after an unrelated switch, because the stale flag finally matches a workspace again.
- Proposed line: add `NamePromptModel.unavailability(state, renaming:, ...) -> Reason?` (cases `renamedWorkspaceGone`, `noShownWorkspaceOnBuildDisplay`, `noDisplay`, `variantIndexOutOfRange(index: Int, count: Int)`). NamePromptController logs when a flag is set and the model is nil: `name prompt not shown kind=\(kind, .public) reason=\(reason, .public) workspace=\(id|none, .public) display=\(key|none, .public)` (category `events`, `.error`, via `EventLog`). Log once per transition into the state, not on every observation.
- Day file: yes. Volume: rare. Priority P1.

#### core-viewmodels-05 NamePromptModel precedence: a pending prompt is silently cancelled
- file:line: NamePromptModel.swift:61-72 (new workspace > rename > saveTemplate > renameTemplate > newVariant > renameVariant). Caller: NamePromptController.swift:38-47 calls `cancelRename`, `cancelSaveTemplate`, `cancelRenameTemplate`, `cancelNewVariant`, `cancelRenameVariant` when `model.isNewWorkspace`.
- Silent today: the user's typed rename or template name is discarded when a new-workspace prompt opens (hotkey or CLI). The model picks one outcome among six, and the controller drops the other five.
- Undiagnosable bug: "my rename/template save vanished". No trace says a new-workspace prompt replaced it.
- Proposed line: in the controller, before cancelling, `name prompt superseded dropped=\(kinds, .public) by=newWorkspace workspace=\(id, .public)`. Category `events`, `.notice`, via `EventLog`. Pass the kinds from the Engine flags; typed text is private and not logged.
- Day file: yes. Volume: rare. Priority P1.

#### core-viewmodels-06 BuildModePanelModel nil while the desk is in build mode
- file:line: BuildModePanelModel.swift:76-78. Caller: BuildModePanelController.swift:28-36 (`watchBuildMode`).
- Silent today: nil when `view != .building`, a name prompt is open, no `buildDisplay`, or the build display shows no workspace. In the `else` branch the controller only orders the panel out. The inconsistent case (`desk.view == .building` but `buildDisplay` nil or its workspace not shown) leaves the user in build mode with no panel and nothing logged.
- Undiagnosable bug: "build mode is on (zones drawn) but there is no panel and ⎋/hotkeys behave oddly".
- Proposed line: when `engine.state.desk.view == .building` and the model is nil, log on transition `build panel hidden reason=\(namePrompt|noBuildDisplay|noShownWorkspace, .public) buildDisplay=\(key|none, .public)`. Category `events`, `.notice` for `namePrompt` (expected) and `.error` for the other two. Add a `BuildModePanelModel.absence(state)` reason helper.
- Day file: yes. Volume: rare (per transition). Priority P1.

#### core-viewmodels-07 Settings window commands: refusals are shown in the UI and never logged
- file:line: SettingsWindowModel.swift:183-195 (`renameRequest`, `renumberRequest`, `ruleSetRequest`), 573-575 (`ruleRemoveRequest`), 580-584 (`deleteRequest`). Callers: WorkspacesPageView.swift:345-352 (`perform`), 355-362 (`prefer`), 435 (`NameField.commit`).
- Silent today: `perform` sends the request through `engine.reply(to:app: "")` and only puts `failure.message` into a `Refusal` shown under the control. The command goes to no socket, so `requestLog: EventLog(.socket...)` never sees it. A refused rename or renumber, a delete the resolver refuses because the alert is stale ("so the resolver refuses what the alert no longer describes", line 578), and a refused `prefer` leave no trace. All requests also carry `ifRevision: nil`.
- Undiagnosable bug: "I renumbered a workspace in Settings and it did not change" or "the delete from Settings did nothing". The UI message is gone once the user moves on.
- Proposed line: in `perform` / `prefer`, log `settings command \(kind, .public) from=\(control, .public) workspace=id:\(id, .public) outcome=\(ok|refused, .public) reason=\(failure.code or message, .public)`. Category `events`, `.notice` when ok, `.error` when refused, via `EventLog`. Private: the typed name or the app bundle id. Public: the command kind, the control and the failure text if it holds no names (check `failure.message` per SW-28 and use a code if it does).
- Day file: yes. Volume: rare (user action). Priority P1.

#### core-viewmodels-08 addRuleChange: a blank UUID is sent as an empty match and the refusal is not traced
- file:line: SettingsWindowModel.swift:567-571 (`addRuleChange`), 490 (`canAddProfile`), 558 (`canAddRule`).
- Silent today: a blank UUID becomes `SlotRule(uuids: [])`, deliberately sent so "the Engine refuses the rule for having no match". Nothing in the model or its caller logs that refusal. The UI-level guards (`canAddProfile`, `canAddRule`) also drop a blank name silently, but those are not sent and are fine.
- Undiagnosable bug: "I added a display rule and the display is still unnamed".
- Proposed line: the Engine (where `ProfileChange` is applied) logs `profile change refused kind=addRule profile=<private> reason=\(noMatch|blankName|duplicateSlot|unknownProfile, .public)`. Category `events`, `.error`. The slot and profile names are private.
- Day file: yes. Volume: rare. Priority P1.

#### core-viewmodels-09 Rename… / menu section absent: the action is dropped when the target display shows nothing
- file:line: StatusMenuModel.swift:295-301 (`if let display = state.targetDisplay, let workspace = state.targetWorkspace`). Caller: Engine+Rename.swift:12 (`guard let target = state.targetWorkspace else { return }`).
- Silent today: with no target display, or a target display that shows no workspace, the whole Arrange/Rename/Delete section is left out, and `openRename()` returns silently. `targetDisplay` is `focusedDisplay ?? mainDisplay?.id` (WorkspaceState.swift:203). Which display is "the target" is a silent pick among several.
- Undiagnosable bug: "Rename… renamed/offered the wrong workspace" on two displays, or "the Rename row is missing". The log does not say which display was the target.
- Proposed line: `Engine.openRename` logs `rename not opened: target display=\(key|none, .public) shows no workspace` (`.notice`) and, on success, `rename opened workspace=\(id, .public) target=\(key, .public) focused=\(key|none, .public) main=\(key|none, .public)`. Category `events`, via `EventLog`.
- Day file: yes. Volume: rare. Priority P1.

#### core-viewmodels-10 LoginItemStatus: `notFound` and unknown values collapse to `notRegistered`, transitions are not logged
- file:line: LoginItemStatus.swift:3-12; SettingsWindowModel.swift:680-685; the mapping is in Sources/KokoPlatform/LoginItem/LiveLoginItemService.swift:12-19; `refresh()` is at LaunchAtLogin.swift:~66.
- Silent today: `SMAppService.Status.notFound` and `@unknown default` both become `.notRegistered`, so the checkbox looks "off" and normal. `refresh()` runs on every app activation and menu open and logs nothing. `setEnabled` logs only a thrown error. A successful register that macOS settles on `requiresApproval` is not logged either.
- Undiagnosable bug: "Launch at login is ticked but koko did not start after reboot." There is no record of when the status became `requiresApproval` or `notFound`, or whether `register()` ran.
- Proposed line: `LaunchAtLogin.refresh()` logs on change only: `login item status \(old, .public) -> \(new, .public) raw=\(SMAppService raw value, .public)`. Category `login-item`, `.notice`. Also `.error` for raw `notFound` or an unknown raw value (`login item status unrecognised raw=\(raw)`). `setEnabled`: `login item \(register|unregister, .public) requested` before and `... settled \(status)` after. Add the error code/domain to the existing failure line (`(error as NSError).domain/code`).
- Day file: yes for the transition and failures (via `EventLog`). Volume: rare (a change only; the refresh itself is frequent, so log only on difference). Priority P1.

#### core-viewmodels-11 SettingsWindowModel: an unmatched active profile silently becomes "no profile"
- file:line: SettingsWindowModel.swift:705 (`profiles.first { $0.name == activeProfile }`), 707-708, 750-751, 773-781. Compare StatusMenuModel.swift:303 (`state.activeProfile`).
- Silent today: if `activeProfile` names no profile, the model shows "No active profile": preferred-display pickers disabled, slot rules empty, arrangements section disabled. `UserSettings+Codable.swift:50` already repairs it at decode (`profiles.contains {...} ? active : nil`), but the repair is not logged. The menu uses `state.activeProfile` while Settings uses the parameter, so the two can disagree.
- Undiagnosable bug: "my profile selection was lost after relaunch" and "Settings says no profile, the menu says Profile home".
- Proposed line: at the decode site (settings loader, platform side): `settings: active profile \(name, .private) is not among \(count, .public) profiles; cleared`. Category `settings`, `.error`, via `EventLog`. The SettingsWindowController also logs once when `model.activeProfile != state.activeProfile` at `.error`: `profile mismatch settings=\(a|none, .private) state=\(b|none, .private)`.
- Day file: yes. Volume: rare. Priority P1.

### P2

#### core-viewmodels-12 Duplicate-key collapses hide invariant violations
- file:line: StatusMenuModel.swift:281 (`desk.shown.first { $0.value == workspace.id }`), SettingsWindowModel.swift:709 (`uniquingKeysWith: { first, _ in first }`), 783 (same for workspaces by id), 724 (waiting places grouped).
- Silent today: if a workspace were shown on two displays (an invariant break), the menu picks an arbitrary display (dictionary order) and the Settings page picks "first". The bug is masked in the UI.
- Undiagnosable bug: "the menu says workspace 2 is on Dell but it is on the Mac".
- Proposed line: a single post-event invariant check in the Engine (pure function `WorkspaceState.invariantViolations()`): `invariant violated: workspace \(id, .public) shown on \(n, .public) displays \(keys, .public)`. Category `events`, `.fault`. The Engine already has `shownBefore/shownAfter`, so the cost is one pass over `desk.shown`.
- Day file: yes. Volume: expected never; per event when it fires (rate-limit to the first occurrence until it clears). Priority P2.

#### core-viewmodels-13 App rules whose number no workspace has
- file:line: SettingsWindowModel.swift:748-749 (`orphanRules`), 739.
- Silent today: such rules stay in `settings.json` and show under "Rules for workspaces that don't exist", but a new window of that app opens "where it appears". Nothing logs it.
- Undiagnosable bug: "my rule for Safari stopped working after I deleted workspace 4".
- Proposed line: Engine, on settings load and on `appRulesChanged`: `app rules: \(n, .public) orphan, workspace numbers \(numbers, .public)`. The bundle ids are private. Category `settings`, `.notice` for a count above 0, via `EventLog`.
- Day file: yes. Volume: rare. Priority P2.

#### core-viewmodels-14 Saved arrangement rows for deleted workspaces or missing displays
- file:line: SettingsWindowModel.swift:783-796 (`byID`, `parts.compactMap`, `deletedWorkspaceTitle`), 504, 797-806.
- Silent today: a saved arrangement slot whose workspace was deleted becomes the text "deleted workspace", and a `part` with no `entry.shown[part.key]` is dropped by `compactMap`. `koko arrangement apply` then skips that slot with no log (the doc says so at line 502-503).
- Undiagnosable bug: "I applied my saved arrangement and the second display kept its old workspace."
- Proposed line: where the apply happens (Engine `applyArrangement`): `arrangement applied combination=\(combo, .public) shown=\(n, .public) skippedDeleted=\(m, .public) skippedUnknownDisplay=\(k, .public)` and one `arrangement skipped display=\(key, .public) workspace=\(id, .public) reason=\(deleted|unknownDisplay, .public)` per skip. Category `events`, `.notice`. Needs the reducer to return the skips with its effects, or the Engine to diff the arrangement against the state.
- Day file: yes. Volume: per apply (rare). Priority P2.

#### core-viewmodels-15 profileReason explains a choice the Engine may not have made that way
- file:line: SettingsWindowModel.swift:772-778 (`chooser`), 757 (`SlotRule.rule(for:)` first matching rule), 751.
- Silent today: the "Chosen by the connected displays: X" text is recomputed in the view from the first connected non-built-in display with a slot. The actual choice is made in `WorkspaceState+ProfileChoice.swift:22-26` (`DisplayProfile.chosen(by:among:)`). The two can disagree. The reducer returns the text `"Profile: <name> (<display>)"` (line 26), which is HUD text and not logged.
- Undiagnosable bug: "the wrong profile became active when I plugged in the Dell".
- Proposed line: Engine, when `activeProfile` changes after an event: `profile \(old|none, .private) -> \(new|none, .private) by=\(display key, .public) connected=\(n, .public) kept=\(Bool, .public)`. Category `events`, `.notice`, via `EventLog`. The data comes from diffing `state.activeProfile` before and after, like `shown`.
- Day file: yes. Volume: rare. Priority P2.

#### core-viewmodels-16 Name prompt lifecycle
- file:line: NamePromptModel.swift:53-88. Caller: NamePromptController.swift:30-60 (`watchPrompt`, `show`).
- Silent today: opening, the kind, and the display the panel opens on (build display vs target display, with the fallback documented at lines 36-39) are not logged. The Engine logs `rename` / `createWorkspace` only when they are confirmed. A cancel is invisible.
- Proposed line: on a nil to non-nil transition, `name prompt shown kind=\(kind, .public) workspace=\(id, .public) display=\(key, .public)`, and on non-nil to nil `name prompt closed kind=\(kind, .public) workspace=\(id, .public)`. Category `events`, `.notice`. The prefilled `text` is private and not logged.
- Day file: yes. Volume: rare (user action). Priority P2.

#### core-viewmodels-17 Build panel lifecycle and the `zones` fallback
- file:line: BuildModePanelModel.swift:93 (`workspace.arrangements[state.currentConfiguration]?.zoneLayout?.zones ?? []`), 83-85, 96. Caller: BuildModePanelController.swift:28-48.
- Silent today: a shown workspace with no arrangement for the current configuration, or no layout, gives an empty Accordion section with no trace. `show(on:)` also returns early when the panel is already visible, so a move of the build display is not logged.
- Undiagnosable bug: "the build panel shows no zones for this display" (one display, one configuration).
- Proposed line: `build panel shown workspace=\(id, .public) display=\(key, .public) zones=\(n, .public) variants=\(n, .public) templates=\(n, .public)` on transition; `.error` if `arrangements[currentConfiguration] == nil` (`build panel: workspace \(id) has no arrangement for configuration \(config)`). Check with the owner whether a missing arrangement is legal there before using `.fault`. Category `events`, `.notice`.
- Day file: yes. Volume: rare. Priority P2.

#### core-viewmodels-18 Delete confirmation lifecycle
- file:line: DeleteConfirmationModel.swift:19-42 (message and detail: "windows stay on screen" vs "come back on screen"). Caller: DeleteConfirmation.swift:14-31.
- Silent today: the alert opening, the user's choice (Delete or Cancel), and which destination the alert named are not logged. The model alone says where the windows will go (`destination`), and the Engine line for `delete` only says it ran.
- Proposed line: `delete asked workspace=\(id, .public) destination=\(id, .public) display=\(key, .public) shown=\(isShown, .public)`, then `delete confirmed` or `delete cancelled` (`.notice`). Category `events`, via `EventLog`. The names in `message` / `detail` are private.
- Day file: yes. Volume: rare. Priority P2.

#### core-viewmodels-19 Status menu: what was shown and who clicked
- file:line: StatusMenuModel.swift:131-141 (`Item.action`: `.switchTo(row.id, display: nil)`), 191, 259-273 (`canSwitch`, `showsWarning`, trust rows, native tiling row), 303-314 (profile vs `displaySettings`), 315.
- Silent today: a menu click turns into the same event as a hotkey or a CLI call, so the per-event line cannot say its origin. `display: nil` on a switch means the Engine picks the display silently. When untrusted, the rows are disabled, so a click that "does nothing" has no record of the trust state at that time.
- Undiagnosable bug: "I switched with the menu and it went to the other display."
- Proposed line: when the menu opens (the existing trigger that refreshes the login item): `status menu opened trust=\(trust, .public) nativeTiling=\(b, .public) target=\(key|none, .public) rows=\(n, .public) unavailableHotkeys=\(n, .public) debug=\(b, .public)`. Category `events`, `.notice`, via `EventLog`. Per click: `menu \(item, .public) target=\(key|none, .public)` before `engine.send`. The Engine could take an `origin` tag (menu, hotkey, cli, settings) for its per-event line.
- Day file: yes. Volume: per user action. Priority P2.

#### core-viewmodels-20 Unavailable hotkeys: the count reaches the menu and the Settings page but not the log
- file:line: StatusMenuModel.swift:315 (`unavailableHotkeys(count:)`), SettingsWindowModel.swift:686-699 (`isUnavailable`).
- Silent today: the models show which combinations failed. I did not read the log code of `HotkeyService.apply` (`refused.append(binding.keys)`, HotkeyService.swift:~100) beyond the start of that function, so this entry is a lead for the platform slice.
- Undiagnosable bug: "⌃⌥⌘2 does nothing."
- Proposed line: in `HotkeyService.apply`, `hotkey refused combination=\(keys.name, .public) row=\(row, .public) status=\(OSStatus, .public)`. Category `hotkeys`, `.error`, via `EventLog`. Key names are not sensitive.
- Day file: yes. Volume: rare (per registration pass; log only the new refusals). Priority P2.

### P3

#### core-viewmodels-21 NameDraft: the no-op and "edit kept over an external rename" decisions
- file:line: NameDraft.swift:22-24 (`nameChanged` keeps the edit), 29-33 (`commit` returns nil unless edited and different; `defer { isEdited = false }`).
- Silent today: a rename made elsewhere while the field is being typed in is not shown, and a commit where the text equals the name sends nothing.
- Proposed line: in `NameField.commit` (WorkspacesPageView.swift:434-436), `settings name committed field=\(workspace|display, .public) sent=\(Bool, .public)` at `.debug`. The text is private.
- Day file: no. Volume: per commit. Priority P3.

#### core-viewmodels-22 Build panel derived flags
- file:line: BuildModePanelModel.swift:86 (`current`: first template wins, so a user template equal to a built-in never shows as current), 87-88 (`canDelete`, `canSaveTemplate`: `(rects ?? []).isEmpty`), 91-92, 96 (`gatherable`: 0 for show all, no seats, a display that shows nothing).
- Proposed line: when the model changes, `build panel flags current=\(idx|none, .public) canDelete=\(b) canSave=\(b) canAddVariant=\(b) canDeleteVariant=\(b) gatherable=\(n)`. Category `events`, `.debug`.
- Day file: no. Volume: per state change while building (use `removeDuplicates`). Priority P3.

#### core-viewmodels-23 Status menu label shortening
- file:line: StatusMenuModel.swift:215-240 (`label(for:)`, `shortened`: `max(width - 1, 0)`, `widths[index] ?? 0`).
- Silent today: the menu bar label is cut to 12 characters; a width of 0 yields "…".
- Proposed line: `menu label showsWarning=\(b, .public) displays=\(n, .public)`, with the label itself private, at `.debug`, when it changes.
- Day file: no. Volume: per switch. Priority P3.

#### core-viewmodels-24 Settings model repairs and picks
- file:line: SettingsWindowModel.swift:717-719 (a preferred slot that matches no slot is appended as `unknown`), 747 (`selectedWorkspace`: target workspace, else the first), 602-607 (`freeSlot` is the first `externo NN` not taken), 757 (`SlotRule.rule(for:)` first matching rule), 762 (an empty model name becomes nil).
- Proposed line: when the Settings window opens, `settings window opened page=\(page, .public) selected=\(id|none, .public) profile=\(active|none, .private) workspaces=\(n) displays=\(n) unknownPreferredSlots=\(n)`. Category `app`, `.debug`.
- Day file: no. Volume: per window open. Priority P3.

## 4. Cross-cutting notes for the lead

- The slice has nothing to log from inside the core. Every real gap is a nil or a refusal that a caller swallows. The cheap fix is a reason enum next to each `init?` and `isCurrent` (`DeleteRefusal`, `NamePromptModel.Unavailability`, `BuildModePanelModel.absence`), still pure, which the caller logs on a transition. The same enums can fill `disabledReason` help text, which several controls lack today.
- Refusals in the reducer (`delete` returns `[]` when `deleteDestination` is nil, WorkspaceState+Delete.swift:60) show up in the Engine line only as `effects 0`. A pure `WorkspaceState.refusal(for: Event) -> String?`, called by the Engine when `effects.isEmpty && state == before`, would add `refused <reason>` to the per-event line without a format change for the existing parsers (append at the end).
- Several view-level decisions are recomputed on every `Observations` tick (`BuildModePanelModel`, `NamePromptModel`, `StatusMenuModel`, `SettingsWindowModel`). Log only on a change (compare with the previous model, they are `Equatable`), never per tick.
- Commands sent from the Settings window skip the socket, so they never reach `EventLog(.socket)`. One `performCommand` helper in the app that logs the kind, the control and the outcome would cover the Workspaces and Displays pages (gaps 07 and 08).
- An `origin` tag on events (menu, hotkey, cli, settings, prompt) would let the Engine's per-event line say who asked. Several "nothing happened" reports are really "which path ran".
- Build identity belongs in the first line of every day file (gap 01).
- The reducer already returns human text in one place (`WorkspaceState+ProfileChoice.swift:26`, `"Profile: ..."`). If a `reason` value were returned with effects, that text and the profile choice could be logged without parsing HUD strings.
- Not checked: the log code of `HotkeyService`, `Engine+Templates`, `Engine+Variants` and the Displays page performers (outside the slice); the private/public status of `CommandFailure.message` (gap 07 asks for a check); whether a missing arrangement for the current configuration is legal (gap 17). No multi-display hand test was done (the owner has not hand-tested multiple monitors), so the multi-display lines in gaps 09, 12 and 15 come from reading the code only.
