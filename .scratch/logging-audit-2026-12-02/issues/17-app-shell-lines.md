# 17: Every alert, prompt and panel path in the app shell writes a line saying what it did, and events say where they came from

**Status:** wontfix
**Blocked by:** 05

**What to build:** The delete and replace alerts, the name prompt, the build-mode panel, the display and app-rule controls of the Settings window, and Rename… write one line for each way they end, including the ways that do nothing today (an alert that never opens, a confirmed action dropped as stale, a prompt replaced by another). The view models report why they returned nil as a closed reason, so the line can print it. An event sent from the menu, the Settings window, the build panel or a prompt is preceded by a line naming that origin.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 17)
Decisions: D1 (the private part reaches the day file in a separate `private` field, printed only with `koko log --private`) and D2 (two always-on tiers) are decided by the owner. D8 (non-Engine code reaches the file through a process-wide `EventLog` sink) is recommended, open at triage. The app-shell views already reach `engine.eventLog`, which is `package let` on the Engine, so these lines do not depend on D8.

## Problem and evidence

The app shell writes 5 log calls in all, and only `url <kind>` reaches the day file (`Sources/KokoSpaces/AppDelegate.swift:42`). The Settings window, the status menu, the build-mode panel, the name prompt and the three confirmation alerts have none. An action that does nothing is therefore indistinguishable from an event that was never sent. For example, `DeleteConfirmation.ask` returns without an alert when its model is nil (`Sources/KokoSpaces/DeleteConfirmation.swift:14`), and drops a confirmed Delete when the desk changed while the alert was open (`:23`). The events log shows only the switch that made it stale.

The new lines are category `events`, `.notice` unless the row says otherwise, and reach the file as soon as they are written through `engine.eventLog` (file column Y). None starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window` (report section 6.3). Window ids and numbers are public. Names a person typed, bundle ids and display names go in the private part.

P1 rows. All are rare.

| ID | Where | Silent today | Proposed line (public text; private part) |
|---|---|---|---|
| P1-109 | `Sources/KokoSpaces/DeleteConfirmation.swift:14, 23`; `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift:21-30, 47-49` | The alert never opens when `DeleteConfirmationModel.init?` is nil (no target display, no destination, workspace gone), or a confirmed Delete is dropped because `isCurrent` is false | `delete not offered ws <id>: <no target display/no destination/gone>`; `delete confirmation stale ws <id>: <shown changed/destination changed/gone>` |
| P1-110 | `Sources/KokoSpaces/VariantDeleteConfirmation.swift:10-14` | A confirmed variant delete returns silently when the workspace is gone or the variant moved (`guard` at `:12-14`) | `variant delete dropped: <reason>` |
| P1-111 | `Sources/KokoSpaces/DisplaysPageView.swift:283-284` | The Replace confirmation is dropped when the combination or the profile changed while the alert was open | `arrangement replace dropped: <combination/profile> changed` |
| P1-112 | `DisplaysPageView.swift:146, 151, 160, 252, 258, 306` | The display naming and arrangement actions do nothing without an active profile | `display rule action dropped: no active profile` |
| P1-113 | `Sources/KokoSpaces/WorkspacesPageView.swift:382-387` | The app chooser drops a pick silently: cancelled, no bundle id, or the app is already ruled to this workspace | `app rule pick dropped: <cancelled/no bundle id/already ruled>`; the bundle id |
| P1-114 | `Sources/KokoSpaces/NamePromptView.swift:46, 113-122` (the call site only; the view was not read in full) | Return confirms even when the confirm button is disabled, and the Engine's `confirm*` return without sending (`Sources/KokoPlatform/Engine/Engine+Rename.swift:19`, `Engine+Templates.swift:59-63`) | `name prompt confirm ignored: <blank/unchanged>` (kind public, typed name private) |
| P1-115 | `Sources/KokoSpaces/NamePromptController.swift:45-51`; `Sources/KokoCore/NamePrompt/NamePromptModel.swift:61-72` | A new-workspace prompt cancels a pending rename, template or variant prompt and its text. The comment says it "does not come back" | `name prompt superseded: dropped [<kinds>] by newWorkspace`; written only when at least one prompt was pending |
| P1-116 | `NamePromptModel.swift:63-83`; `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:76-78`; `Sources/KokoSpaces/BuildModePanelController.swift:25-49`; `NamePromptController.swift:35-58`, `:79-87` | A prompt flag whose model is nil, or build mode with no panel, leaves the UI stuck with no trace. A missing screen skips the panel placement | `.error`: `name prompt not shown kind <k>: <reason>`; `build panel hidden while building: <reason>` |
| P1-117 | `Sources/KokoPlatform/Engine/Engine+Rename.swift:10-14`; `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:295-301` | Rename… returns silently when the target display shows no workspace, and the target display is never recorded | `rename not opened: target display <key/none> shows no workspace`; `rename opened ws <id> target <key>` |

P2 rows.

| ID | Where | Silent today | Proposed line |
|---|---|---|---|
| P2-14 | `Sources/KokoPlatform/Engine/Engine+Menu.swift:6-9`; `Sources/KokoSpaces/StatusMenu.swift`; `WorkspacesPageView.swift:82-84, 214-249, 366-370`; `Sources/KokoSpaces/BuildModePanelView.swift:55-172` | Events sent from the menu, the Settings window and the build panel carry no origin. The `events` line `#n <kind>` cannot tell a click from a hotkey | `origin <menu/settings/panel/prompt> <kind>`, written before the event |
| P2-45 | `Sources/KokoPlatform/Setup/AccessibilityEntryResetter.swift:13-16` | The owner declining the reset is silent (`guard confirm() else { return }`) | `tcc reset declined` |
| P2-46 | `DeleteConfirmation.swift`; `VariantDeleteConfirmation.swift`; `Sources/KokoSpaces/TemplateOverwriteConfirmation.swift`; `WorkspacesPageView.swift:50-61` | Alerts asked and answered are unrecorded | `confirm <kind> <asked/accepted/cancelled>` |
| P2-47 | `Sources/KokoSpaces/SetupWindowController.swift:27-50` | The setup window opening and closing | `setup window <shown/closed> sections [..]` |
| P2-48 | `Sources/KokoSpaces/SetupWindowView.swift:53-56` | The result of `NSWorkspace.open` is ignored | `open system settings failed` |
| P2-49 | `Sources/KokoSpaces/SettingsWindowController.swift:28-52` | The Settings window opening, closing and its page | `settings window <opened page <p>/closed>` |
| P2-50 | `DisplaysPageView.swift:187-190` | The result of copying a display UUID is ignored | `copy uuid failed` |
| P2-51 | `BuildModePanelController.swift:26-48`; `BuildModePanelModel.swift:83-96` | The panel shown or hidden, not moved on a display change, with no zones | `build panel <shown display <d> zones <z>/hidden/not moved>` |
| P2-52 | `NamePromptController.swift:36-87`; `NamePromptView.swift:64-133` | The prompt opened, replaced, cancelled, or its text reset | `name prompt <shown kind <k>/cancelled/reset>`; the text private |
| P2-53 | `BuildModePanelView.swift:186-193` | A name commit that is blank or unchanged resets the field with no trace | Debug tier only (file column D) |
| P2-54 | `BuildModePanelController` and `NamePromptController` watch loops | A controller's watch loop ends and the panel stops following the state | `.error`: `<controller> watch ended` |

Issue 10 (decision notes and refusal reasons) writes `settings command <kind> from <control/menu> -> <ok/refused <slug>>` for the Settings-window and menu actions that go through `commandReply` (P1-50). The origin line of P2-14 is for the events these views send directly, and the two do not repeat each other.

## Acceptance criteria

- [ ] Each P1 row writes its line at the point where the action ends without effect, with the reason from the table. A line for a path that works is not written twice.
- [ ] `DeleteConfirmationModel`, `NamePromptModel` and `BuildModePanelModel` report why they are nil as a closed reason enum, and the lines print that value. A stale delete names which of its two checks failed.
- [ ] A new-workspace prompt that replaces a pending prompt writes one line listing the dropped kinds, and none when nothing was pending.
- [ ] A prompt flag with a nil model, and build mode with no panel, write one `.error` line each, once per transition and not on every state change (the watch loops run on every state change).
- [ ] An event sent from the menu, the Settings window, the build panel or a prompt is preceded by `origin <origin> <kind>`. A hotkey, the socket and a URL are not given an origin line.
- [ ] Every P2 row in the table writes its line. P2-53 goes to the debug tier only.
- [ ] No typed name, bundle id, display name or title is in a public part. The typed text is in the private part only.
- [ ] The `processed` line and the oracle's four shapes are unchanged (report section 6.3).
- [ ] Tests, written first and seen failing: view-model tests (`DeleteConfirmationModelTests`, `NamePromptModelTests`, `BuildModePanelModelTests`) that assert the outcome enums the lines print.
E2E: quick, presets-02

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: `VariantDeleteConfirmation.swift:17-21` is the cited range for P1-110 in the report. The workspace lookup and the guard are at `:10-14`, so that range is used here.
- 2026-12-02: The report did not open `NamePromptView` (P1-114). Only the `confirm` call site was read for this Issue.
- 2026-12-02: The SwiftUI view paths (alert buttons, page views) have no test target (`Package.swift` has none for `KokoSpaces`), so the criteria that need a view are checked by the model tests, by reading the code, and by the E2E run.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). The alert, prompt and panel dead ends are rare and show on screen; P1-114 and P1-116 would mislead, and P1-112 guards nothing. P1-117 is covered by Issue 24's `focus display` line plus `#n rename`. The origin line, written in `Engine.choose`, would label the Settings window's New Workspace button as a menu click, since both call it, and it would not have helped B15. Hotkeys, URLs and the socket write their own lines, and most UI-only event kinds have one sender. If a bug needs a menu click told from a Settings click, add an origin argument at the send sites then.
