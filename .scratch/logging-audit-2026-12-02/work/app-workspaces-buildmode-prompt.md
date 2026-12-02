# Logging audit: app-workspaces-buildmode-prompt

Slice: the Settings window's Workspaces page, the build-mode panel (view and controller), the name prompt (view and controller). All in `Sources/KokoSpaces/`.

## 1. Files read

All five files were read in full.

| File | Lines |
|---|---|
| Sources/KokoSpaces/WorkspacesPageView.swift | 437 |
| Sources/KokoSpaces/BuildModePanelView.swift | 217 |
| Sources/KokoSpaces/BuildModePanelController.swift | 67 |
| Sources/KokoSpaces/NamePromptView.swift | 134 |
| Sources/KokoSpaces/NamePromptController.swift | 102 |
| Total | 957 |

Out of slice, read only to judge what the slice sends and what is already recorded: `Engine+Rename.swift`, `Engine+Templates.swift`, `Engine+Variants.swift`, `Engine+Command.swift`, `Engine+Settings.swift` (`setPreferredSlot`), `Engine+ReadModel.swift` (`reply(to:app:)`), `EventLogLine.swift`, `CommandLogLine.swift`, `LiveCommandSocketServer.swift` (`answer`), `PanelPlacement.swift`, `DeleteConfirmation.swift`, `NamePromptModel.swift`, `NameDraft.swift`.

## 2. Existing logs

There are no log calls in the slice: no `Logger`, no `EventLog`, no print. The five files do not `import os`.

| file:line | category | level | public | private | reaches day file | problem |
|---|---|---|---|---|---|---|
| none | - | - | - | - | - | The whole slice is silent. |

What is recorded only indirectly, by the Engine (not by the slice):

- Every `engine.send(event)` and `engine.choose(.newWorkspace)` writes one `events` line from `Engine.process`. The kinds are `newWorkspace`, `rename <id>`, `delete <id> display <k> into <n>`, `setBuildMode <bool>`, `focusDisplay <k>`, `chooseVariant <i> display <k>`, `addVariant display <k>`, `renameVariant <i> display <k>`, `chooseTemplate display <k> zones <n>`, `setAccordion zone id <z> <dir|none>`, `gather display <k>`, `cancelNewWorkspace`, `renumberWorkspace <id> to <n>`, `appRulesChanged rules <count>` and `displayProfilesChanged profiles <n> active set|none`.
  - Those lines say nothing about which UI control sent the event. The `url` and `hotkey` entries do get their own `events` lines (`EventLogLine.url`/`hotkey`). The status-menu items and every Settings or panel control do not.
  - `appRulesChanged` carries only a count, not which app or workspace the rule is for, or whether `switch` was set.
  - `displayProfilesChanged` does not say which workspace or slot was preferred.
- The Settings page sends `rename`, `renumber`, `delete`, `rule-set`, `rule-remove` and `prefer` through `engine.reply(to:app: "")` and `engine.setPreferredSlot`. That bypasses `LiveCommandSocketServer.answer`, so these requests get no `socket` line (`CommandLogLine.handled`). The same request from the `koko` CLI gets `<command> -> <outcome> wait N ms took N ms`.
- Refusals shown in red on the page leave no trace anywhere.
- The reducer is pure and logs nothing. The `events` line of a refused or no-op event looks like the line of one that worked, except for the `effects 0` count.
- The prompt state (`renaming`, `isNamingTemplate`, `renamingTemplate`, `isNamingVariant`, `renamingVariant`) is held by the Engine. Its open, confirm, cancel and silent-guard transitions are not logged (`Engine+Rename`, `+Templates`, `+Variants`). The call sites are in this slice.

## 3. Gaps

Proposed lines use `engine.eventLog.log(...)` (category `events`, same path as `EventLogLine.hotkey`/`url`) so they reach the day files. The `package` access of `Engine.eventLog` works from the app target. A new `EventLogLine.ui(...)` builder would keep the text in one place and testable. Where a line is purely local to a controller, an `os.Logger(category: "ui")` line is also fine. The "day file" answer says whether it should reach the day file.

Privacy: workspace ids and numbers, display keys, event kinds, counts and refusal codes are public. Typed names, bundle ids, template and variant names, and window or panel frames are private (SW-28).

### P1: failure, drop, refusal or fallback with no trace

**app-workspaces-buildmode-prompt-01**
- Where: `WorkspacesPageView.swift:345-352`, `perform(_:from:)`. It is used by the Name field (148), renumber (238, 245), rule switch (289), rule remove (56), Delete Workspace (222) and Add App (388).
- Symbol: `perform`, the `if case .failure(let failure, _, _) = await engine.reply(to: request, app: "").outcome` branch.
- Silent today: the refusal goes into `@State refusal`, red text under the control, then vanishes at the next change. The UI path skips the socket handler, so no `socket` line exists for it, success or failure. A successful no-op (`.mutation` with `changed == false`) is also invisible.
- Undiagnosable bug: "I renamed the workspace and it stayed the old name", or "the Switch to it toggle flipped back". The log has no `rename ... -> refused (name_taken)`. A `revision_conflict`, `not_ready` or `not_trusted` refusal cannot be told from a request that never left the view.
- Proposed line (category `events`; `Level`: `.notice` on a refusal, `.debug` on success):
  - Refusal: `ui settings <command> refused code <code>`. Private: the failure message, since it may name an app or a workspace.
  - Success (events `.notice`, as a user action): `ui settings <command> ok changed <bool> took <ms> ms`.
  - `<command>` is the request name (`rename`, `renumber`, `delete`, `rule-set`, `rule-remove`), plus `workspace <number or id>` as the public part of the request.
- Better route (see section 4): log inside `Engine.reply(to:app:)` when `app` is empty, by calling `CommandLogLine.handled`, so the UI path writes the same `socket`-style lines as the CLI path. Then this view needs only the origin tag.
- Day file: yes. Volume: per user action, rare (a handful per session).

**app-workspaces-buildmode-prompt-02**
- Where: `WorkspacesPageView.swift:356-361`, `prefer(_:for:)`, and the Picker binding at 157-160.
- Silent today: the preferred-display picker calls `engine.setPreferredSlot`. A refusal string goes only into the red text. Success writes `displayProfilesChanged profiles n active set` with no workspace and no slot. The CLI `prefer` would give a `socket` line.
- Undiagnosable bug: "the workspace opens on the wrong display after reconnect". Nobody can tell whether the preference was set, cleared or refused (slot not in the profile, no active profile).
- Proposed line: `ui settings prefer workspace <number> slot set|cleared -> ok` and `ui settings prefer workspace <number> refused`. Private: the slot name (the owner's display slot names; the code treats them as private in `combination`) and the refusal message.
- Level: `.notice`. Day file: yes. Volume: per user action.

**app-workspaces-buildmode-prompt-03**
- Where: `WorkspacesPageView.swift:382-384` (the guard) and `387` (the second guard), in `chooseApp(for:)`.
- Silent today:
  - (a) The user cancels the open panel (runModal not `.OK`).
  - (b) `panel.url` is nil.
  - (c) `Bundle(url:)?.bundleIdentifier` is nil: an app without a bundle id is picked and nothing happens. The doc comment promises this, but the user sees nothing and the log shows nothing.
  - (d) The app is already ruled to this workspace's number (`existing?.workspace == item.number`): a deliberate no-op.
- Undiagnosable bug: "Add App… did nothing for my app". It could be a cancel, a bundle with no id (some Electron or helper bundles), or the rule already existing.
- Proposed lines (category `events`):
  - (c) `ui settings addApp no bundle id` (`.error`, since it is a refusal the user cannot see).
  - (d) `ui settings addApp already ruled to workspace <number>` (`.notice`). Private: the bundle id.
  - (a) and (b): `ui settings addApp cancelled` at `.debug`.
  - A success line comes from gap 01 (`rule-set`), tagged `addApp`.
- Day file: yes for (c) and (d). Volume: rare.

**app-workspaces-buildmode-prompt-04**
- Where: `NamePromptView.swift:46` (`.onSubmit { confirm(model) }`) and `113-122` (`confirm`). The Engine side is `Engine+Rename.swift:18-22`, `Engine+Templates.swift:58-66`, `88-92` and `Engine+Variants.swift:41-47`, `67-74`.
- Symbol: `NamePromptView.confirm(_:)`.
- Silent today: Return calls `confirm` even when the Create/Rename/Save/Add button is disabled by `refusal(model) != nil` (the button is disabled, `onSubmit` is not). The Engine functions `guard ... else { return }` and send nothing, keep the prompt open, and log nothing. This happens for a blank or taken template or variant name, for `confirmRename` with no `renaming`, and for an `isNamingTemplate` that was cleared by build mode ending.
- Undiagnosable bug: "I press Return in Save as template and nothing happens". It could be a taken name, a blank name, or the prompt flag cleared while the panel was still open. There is no way to tell afterwards.
- For `.newWorkspace` the view sends `.rename(model.workspace, to: name)` with no refusal check. A blank name is the reducer's decision, and the `events` line `rename <id>` hides the outcome.
- Proposed lines (category `events`):
  - `ui namePrompt <kind> confirm refused reason taken|blank|noprompt` (`.notice`). Private: the typed name.
  - `ui namePrompt <kind> confirm workspace <id>` (`.notice`) on a real confirm.
  - `<kind>` is `newWorkspace|rename|saveTemplate|renameTemplate|newVariant|renameVariant`.
- Cleaner: make the `confirm*` Engine methods return `Bool` or a refusal reason and log there.
- Day file: yes. Volume: per user action, rare.

**app-workspaces-buildmode-prompt-05**
- Where: `NamePromptController.swift:45-51`.
- Symbol: `watchPrompt`'s `if model.isNewWorkspace { engine.cancelRename() ... cancelRenameVariant() }`.
- Silent today: a new workspace prompt throws away any open Rename, Save as template, template Rename, New variant or variant Rename prompt, and the doc comment says it "does not come back". Nothing records that a prompt was dropped or which one. The Observations closure runs on every state change, so the calls repeat harmlessly while the new-workspace prompt is open.
- Undiagnosable bug: "my template name prompt vanished". The cause is a new workspace being created by `+` or the menu or a hotkey while the other prompt was open.
- Proposed line: `ui namePrompt newWorkspace replaces <list>` (`.notice`), written only when at least one of `engine.renaming`, `isNamingTemplate`, `renamingTemplate`, `isNamingVariant`, `renamingVariant` is non-nil before the cancels. `<list>` is the kinds, for example `rename saveTemplate`. Private: none (kinds only).
- Day file: yes. Volume: rare.

**app-workspaces-buildmode-prompt-06**
- Where: `BuildModePanelController.swift:44-47` (`show(on:)`) and `NamePromptController.swift:81-84` (`show(_:)`).
- Silent today:
  - `PanelPlacement.topLeft(...)` returns nil (no `NSScreen`), and the `if let` skips placement. The panel is then ordered front wherever AppKit left it.
  - `contentViewController?.view.fittingSize ?? .zero` falls back to a zero size.
  - `PanelPlacement.index(of:in:)` falls back to the first screen when no screen matches the display (`?? 0`), so a panel can open on the wrong monitor with no trace.
- Undiagnosable bug: "the build panel or name prompt appeared on the wrong display, or at the corner of the screen, or tiny". Multi-display is still hand-untested, so this matters.
- Proposed lines (category `events`):
  - `ui buildPanel placement failed display <key> no screen` and `ui namePrompt placement failed ...` (`.error`).
  - `ui buildPanel placed display <key> screens <n>` (`.notice`). Private: the top-left and the size.
  - `ui panel size fallback zero` (`.error`) when `fittingSize` is nil.
  - The match-vs-fallback case needs `PanelPlacement` itself (out of slice) to return whether the display matched.
- Day file: yes (these are decisions about where the UI went). Volume: per panel open, rare.

### P2: lifecycle, state transitions, outcomes, user actions

**app-workspaces-buildmode-prompt-07**
- Where: `BuildModePanelController.swift:27-36` (the watch loop).
- Silent today: the panel being shown and hidden. The loop shows on a display and hides on nil, with no record.
- Undiagnosable bug: "the build panel did not appear after Arrange on Screen" or "did not go away".
- Proposed lines (category `events`, `.notice`): `ui buildPanel shown display <key>` and `ui buildPanel hidden`. Log the hide only when `panel?.isVisible == true`.
- Day file: yes. Volume: per build-mode entry and exit, rare.

**app-workspaces-buildmode-prompt-08**
- Where: `BuildModePanelController.swift:43` (`guard !panel.isVisible else { return }`).
- Silent today: when the build display changes while the panel is visible, the panel is not moved and not re-sized. That is an early return that drops placement work.
- Undiagnosable bug: "the build panel stays on the old display after I arranged a workspace on another display".
- Proposed line: `ui buildPanel kept display <old placement> build display <key>`, as `.debug`. The Observations closure only emits the display, so it runs on a change of display, not on every state change. If the lead wants this to reach the day file, `.notice` costs one line per build-display change while the panel is visible. The old display is not stored, so keep a `placedOn: DisplayID?`.
- Day file: optional. Volume: rare.

**app-workspaces-buildmode-prompt-09**
- Where: `NamePromptController.swift:44-54` (the loop) and `79-87` (`show`).
- Silent today: the prompt opening, being re-placed (guard at 79-80 returns early on every state change while it is visible) and closing. The only trace is the Engine event for the confirmed or cancelled event, and a plain Rename prompt has no event at all.
- Undiagnosable bug: "the Rename… prompt never showed", "it came back after I cancelled it".
- Proposed lines (category `events`):
  - `ui namePrompt shown <kind> workspace <id> display <key>` (`.notice`), at 85-86 when the guard passes.
  - `ui namePrompt closed <kind>` (`.notice`) in the else branch at 54, using `placedFor?.kind`, only when the panel was visible.
  - `ui namePrompt kept <kind>` (`.debug`) at the guard at 79-80.
- Day file: yes for shown and closed. Volume: per prompt, rare.

**app-workspaces-buildmode-prompt-10**
- Where: `NamePromptView.swift:74-77`, `.task(id: model)`.
- Silent today: `name = model.text` runs every time `model` changes. `NamePromptModel` is `Equatable` with `workspace`, `text`, `kind` and `display`. For a Rename prompt, `display` is `state.targetDisplay`, which follows the focused display, so a focus change or a rename of the workspace while the field is being typed in replaces the typed text with the pre-filled one, silently.
- Undiagnosable bug: "the text I typed in Rename… disappeared".
- Proposed line: `ui namePrompt reseeded <kind> workspace <id> display <key>` (`.debug`). Private: the typed text length is acceptable public (`typed <n> chars`); the text stays private. Alternatively `.notice` when the field had typed text (`name != previous model.text`), as that is a lost edit.
- Day file: optional. Volume: per state change that alters the model while the prompt is open; low.

**app-workspaces-buildmode-prompt-11**
- Where: `NamePromptView.swift:64` (Cancel and Esc) and `124-133` (`cancel`).
- Silent today: cancelling. Only `.newWorkspace` sends an event (`cancelNewWorkspace`, logged by the Engine). The other five cancels just clear Engine state.
- Proposed line: `ui namePrompt <kind> cancelled workspace <id>` (`.notice`). Private: none.
- Day file: yes. Volume: rare.

**app-workspaces-buildmode-prompt-12**
- Where: `BuildModePanelView.swift:186-193`, `commitName`, reached from Return (46), focus loss (79) and `.onDisappear` (81).
- Silent today: the guard at 188-191 resets the field without sending anything when the text is blank or equal to the current name. A blank name is a refusal the user cannot see. The `onDisappear` commit sends `.rename(model.workspace, ...)` with the `model` captured at the time of the last body render. After Delete or a switch ends build mode it can address a workspace that no longer exists, and the Engine line `rename <id>` looks like a normal one.
- Undiagnosable bug: "the name I typed in the build panel was not kept". The cause could be a blank name, the unchanged name or a stale workspace.
- Proposed lines (category `events`):
  - `ui buildPanel name dropped blank workspace <id>` (`.notice`).
  - `ui buildPanel name commit via return|focus|disappear workspace <id>` (`.debug`), with the trigger passed in.
  - Private: the typed text.
- Day file: the blank refusal, yes. Volume: rare.

**app-workspaces-buildmode-prompt-13**
- Where: `BuildModePanelView.swift:72` (Save as template…, `engine.openSaveTemplate()`), `135` (Rename variant, `openRenameVariant`), `143` (New variant…, `openNewVariant`), `156` (Rename template, `openRenameTemplate`), `158` (Overwrite, `TemplateOverwriteConfirmation.ask`), `137` (Delete variant, `VariantDeleteConfirmation.ask`), `67` (Delete workspace, `DeleteConfirmation.ask`).
- Silent today: each `open*` has a `guard` that returns without effect (outside build mode, no zones, nine variants, index with no variant, template not found). The buttons are disabled by the model in the normal case, so the guards fire only on a race, but then there is no trace. The confirmation dialogs (`NSAlert`) leave no record of "asked", "cancelled", "confirmed".
- Undiagnosable bug: "I chose Save as template… and no prompt came up".
- Proposed lines (category `events`): `ui buildPanel <action> refused reason <notBuilding|noZones|maxVariants|noVariant|noTemplate>` (`.notice`). `ui <dialog> asked|confirmed|cancelled workspace <id>` (`.notice`) for the three alerts. Private: template and variant names.
- Needs `open*` to return a `Bool` or reason; the guards are in `Engine+Templates.swift:47`, `78`; `Engine+Variants.swift:31`, `58`.
- Day file: yes. Volume: rare.

**app-workspaces-buildmode-prompt-14**
- Where: `WorkspacesPageView.swift:219-224`, the Delete Workspace button, and `BuildModePanelView.swift:66-68`.
- Silent today:
  - `DeleteConfirmation.ask` (out of slice) returns without a trace when `DeleteConfirmationModel(...)` is nil (the last workspace).
  - It drops the delete without a trace when the alert is cancelled.
  - It drops the delete without a trace when `model.isCurrent(in: engine.state)` is false after `runModal()`. The state changed while the alert was open, so the delete the user confirmed is silently not sent.
- Undiagnosable bug: "I confirmed Delete and the workspace is still there". `isCurrent == false` is the most likely cause, and it has no trace.
- Proposed lines (category `events`, `.notice`): `ui deleteWorkspace asked workspace <id>`, `ui deleteWorkspace cancelled`, `ui deleteWorkspace stale, not sent workspace <id>` and `ui deleteWorkspace confirmed workspace <id> into <n|auto>`. The logging belongs in `DeleteConfirmation.swift` (out of slice); the call sites in the slice only need the origin tag `settings` or `buildPanel`.
- Day file: yes. Volume: rare.

**app-workspaces-buildmode-prompt-15**
- Where: `WorkspacesPageView.swift:50-61` (alert), `55-57` (confirm), `58` (Cancel), `313-315` (`removeButton`).
- Silent today: "Remove app rule?" asked, cancelled or confirmed. The confirmed path ends in `perform(ruleRemoveRequest)`, which is gap 01. Cancel has no trace.
- Proposed lines (category `events`, `.notice`): `ui settings removeRule asked`, `ui settings removeRule cancelled`, and the confirm line from gap 01. Private: the bundle id.
- Day file: yes. Volume: rare.

**app-workspaces-buildmode-prompt-16**
- Where: `WorkspacesPageView.swift:82-84` (`+` box), `214` and `366-370` (Arrange on Screen…), `237-249` (move left/right), `159` (picker), `285-290` (rule switch), `148` (`NameField` rename), `74-77` (selection).
- Silent today (origin of events): these controls call `engine.send` or `engine.choose`, and the Engine writes `newWorkspace`, `focusDisplay <k>`, `setBuildMode true`. Nothing says the Settings page sent them, and the Settings page is one of several routes (menu, hotkey, URL, CLI). For `arrange`, the guard at 367 (`item.display` nil) is a silent return, and the conditional `focusDisplay` at 368 is not named.
- Undiagnosable bug: "build mode started on the wrong display after Arrange on Screen". The `events` lines show `focusDisplay`/`setBuildMode`, and not that the page chose the focus-first path or that the guard dropped it.
- Proposed lines (category `events`, `.notice`, user actions):
  - `ui settings newWorkspace` (`+`).
  - `ui settings arrange workspace <id> display <key> focus first|already target` and `ui settings arrange refused no display workspace <id>`.
  - `ui settings renumber workspace <id> to <n>`.
  - `ui settings rule workspace <number> switch <bool>` (the toggle). Private: the bundle id.
  - `ui settings select workspace <id>` at `.debug`.
  - The `perform`-based ones are covered by gap 01 if it logs the request; keep one line per action, not two.
- Day file: yes except select. Volume: per user action, rare.

**app-workspaces-buildmode-prompt-17**
- Where: `BuildModePanelView.swift:55` (Gather), `74` (Done), `97` (accordion picker), `119` (variant button), `172` (template tile), `192` (rename).
- Silent today: origin only; the Engine already writes `gather display <k>`, `setBuildMode false`, `setAccordion zone id <z> <dir>`, `chooseVariant <i> display <k>`, `chooseTemplate display <k> zones <n>`, `rename <id>`. Gather's useful number is `model.gatherable` (how many seated apps have windows in hidden workspaces), which does not reach the log. The accordion line carries no workspace, and the template line no template index or whether it is one of the user's.
- Proposed lines (category `events`, `.notice`): `ui buildPanel gather display <key> gatherable <n>`; `ui buildPanel chooseTemplate index <i> yours <bool>` (private: the template name). The rest need no new line beyond an origin tag.
- Day file: yes. Volume: per user action, rare.

**app-workspaces-buildmode-prompt-18**
- Where: `BuildModePanelController.swift:26-37`, `NamePromptController.swift:36-57` (the `Task` loops), `isolated deinit` at 19-21 and 25-27.
- Silent today: if `guard let self else { return }` runs (controller deallocated), or the `Observations` stream ends, the loop stops and the panel will never show again. Nothing records that the loop exited.
- Undiagnosable bug: "after some time the build panel and name prompt stopped appearing". This would be a dead watch Task.
- Proposed lines (`.error`): `ui buildPanel watch ended` and `ui namePrompt watch ended`, written after the `for await` loop ends or at the `guard let self` return. `.debug` at the start: `ui buildPanel watch started`.
- Day file: yes for the end (only fires on a defect). Volume: once.

### P3: verbose trace worth having at .debug

**app-workspaces-buildmode-prompt-19**
- Where: `BuildModePanelController.swift:51-65` (`makePanel`), `NamePromptController.swift:89-101` (`makePanel`).
- Proposed lines: `ui buildPanel created`, `ui namePrompt created`. `.debug`. Rare.

**app-workspaces-buildmode-prompt-20**
- Where: `NamePromptController.swift:86` (`makeKeyAndOrderFront`).
- Silent today: the class comment says `NSApp.activate()` can be refused, so the panel makes itself key. Whether it actually became key is not recorded.
- Proposed line: `ui namePrompt key <bool>` right after the call, from `panel.isKeyWindow`, as `.debug`. It can be false right after the call on some systems, so read it next runloop if needed.
- Volume: per prompt.

**app-workspaces-buildmode-prompt-21**
- Where: `WorkspacesPageView.swift:43-45` (`selected` falls back from a stale `selection` to the model's `selectedWorkspace`, or to the first item when none matches).
- Silent today: a deleted or renumbered workspace changes the page selection without a trace.
- Proposed line: `ui settings page selection fallback from <id>` (`.debug`), via `onChange(of:)` of the resolved id. Do not log inside `body`: it runs on every render.

**app-workspaces-buildmode-prompt-22**
- Where: `WorkspacesPageView.swift:376-389` (`panel.runModal()` blocks the main actor), `NameField` at 430 and 435.
- Proposed lines: `ui settings addApp panel closed after <ms> ms` (`.debug`). While `runModal` runs, queued Engine events wait on the main actor, so a long modal explains a switch that arrived late.
- Optional: `ui settings nameField commit via return|focus` (`.debug`) for `NameField`'s two triggers, since Return and focus loss each send a rename.

**app-workspaces-buildmode-prompt-23**
- Where: `WorkspacesPageView.swift:324-331` (`appIcon`), `AppDisplayName.icon(app)` nil.
- Not worth a log: it runs per render. If needed, log once per bundle id in the model, not in the view.

## 4. Cross-cutting notes for the lead

1. **The UI-originated `reply(to:app: "")` path loses the CLI's `socket` line.** The simplest high-value fix is one place: in `Engine.reply(to:app:)` (or `commandReply`), when `app` is empty (UI), call `CommandLogLine.handled` and write it to `EventLog(.socket)` with a `ui` tag. That covers gaps 01, 02, 03 (success) and 15 for every Settings page, not only this slice.
2. **Silent `guard ... else { return }` in the Engine's `open*`, `confirm*` and `cancel*` methods.** Make them return a `Bool` or a reason enum and log at the call site. The pairs are `Engine+Rename`, `+Templates`, `+Variants`. `DeleteConfirmation`, `VariantDeleteConfirmation` and `TemplateOverwriteConfirmation` (not read here) have the same shape: ask, cancel, `isCurrent` false.
3. **A tiny helper `EventLogLine.ui(_ area: String, _ action: String, ...)`** keeps the `ui <area> <action> ...` text format in one tested place, as `url` and `hotkey` already do. It avoids touching the format of existing `events` lines the e2e oracle parses. A new `ui` prefix would not break `e2e/src/oracles/events.ts` if the parser ignores unknown prefixes. The lead should check this.
4. **Observations loops fire often.** The `NamePromptController` closure watches the whole prompt model and runs on every state change. Log only on a transition (visible to hidden, kind change, new prompt) and keep the rest at `.debug`.
5. **SW-28:** typed names, bundle ids, template and variant names and panel frames go in `private:`. Workspace ids, numbers, display keys, kinds and counts are public.
6. **Not checked:** the `settings.json` rule writes after `rule-set` (`writeSettings` failures) are in `Engine+Settings`, outside this slice. I did not read `DeleteConfirmation` siblings, `NameDraft` callers for displays, or `SettingsWindowModel` request builders.
