# Logging audit: app-lifecycle-menu-setup (app)

Slice: the SwiftUI/AppKit shell of koko spaces: composition root, app delegate, entry point, status menu, debug menu, setup window and the three confirmation alerts.

Context read besides the slice (to judge what each action reaches): `Engine+Menu.swift`, `Engine.swift` (`start`, `send`, `process`), `Engine+Termination.swift`, `Engine+Trust.swift`, `Engine+Rename.swift`, `Engine+Templates.swift` (`overwriteTemplate`), `Engine+Settings.swift` (`changeArrangement`, `arrangementReply`, `writeSettings`), `EventLog.swift`, `EventLogLine.swift`, `EventLogRecord.swift`, `SingleInstance.swift`, `LiveInstanceDetector.swift`, `TCCAccessibilityEntryResetter.swift`, `AccessibilityEntryResetter.swift`, `DebugProbes.swift`, `StatusMenuStore.swift`, `LiveSettingsFile.swift`, `SwitchURL.swift`, `DeleteConfirmationModel`, `e2e/src/oracles/events.ts` (any line that is not `hotkey|url|#n|announce|dropped park` parses as `{type:"other"}`, so a new line shape in `events` does not break the oracle), and the "Event log" section of `docs/spec/persistence-and-recovery.md`.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoSpaces/KokoSpacesApp.swift | 134 |
| Sources/KokoSpaces/AppDelegate.swift | 46 |
| Sources/KokoSpaces/KokoSpacesMain.swift | 19 |
| Sources/KokoSpaces/StatusMenu.swift | 131 |
| Sources/KokoSpaces/StatusMenuLabel.swift | 21 |
| Sources/KokoSpaces/DebugMenu.swift | 32 |
| Sources/KokoSpaces/SetupWindowView.swift | 73 |
| Sources/KokoSpaces/SetupWindowController.swift | 60 |
| Sources/KokoSpaces/DeleteConfirmation.swift | 30 |
| Sources/KokoSpaces/VariantDeleteConfirmation.swift | 29 |
| Sources/KokoSpaces/TemplateOverwriteConfirmation.swift | 21 |
| **Total** | **596** |

Whole slice has 5 log calls (4 bare `Logger`, 1 `EventLog`). `StatusMenu`, `StatusMenuLabel`, `DebugMenu`, `SetupWindowView`, `SetupWindowController`, `DeleteConfirmation`, `VariantDeleteConfirmation`, `TemplateOverwriteConfirmation` and `KokoSpacesMain` contain none.

## 2. Existing logs

### In the slice

| file:line | category | level | public part | private part | reaches day file? | problem |
|---|---|---|---|---|---|---|
| KokoSpacesApp.swift:95 | app | notice | `another copy asked koko to show itself` | none | no (bare Logger) | Says the request came, not what koko did with it: line 96 shows the setup window only when `engine.trust != .trusted`, else nothing happens, and the line is the same in both cases. Not in the day file, so it is gone after about 16 h. |
| KokoSpacesApp.swift:111 | app | notice | `launched` | none | no | Vague. Carries no version, pid, bundle id, bundled/unbundled, macOS version, trust, or where the settings came from. The name also collides with the Engine's `#0 launched` event line (which is the post-trust launch, not the app start). Not in the day file, so `koko log` has no run boundary except the `#0` index restart. Logged at the end of `init`, before the first trust reading, so it cannot say if koko starts trusted. |
| KokoSpacesApp.swift:122 | app | notice | `quit from the menu` | none | no | Fine as text. Never persisted: the day file gets only the Engine's `quit` event line, which cannot tell a menu quit from a logout or a system termination. |
| AppDelegate.swift:34 | url | notice | `dropped a URL that is not a switch URL: ` | the URL (default privacy, so private) | no | Over-redacted: the reason (wrong scheme, wrong host, no `number`, number outside 1...9, path not empty) is lost because the whole URL is private and the public text names no reason. Never persisted, and a lost bar click is exactly what the owner debugs after the fact. |
| AppDelegate.swift:38 | url | notice | `dropped a switch URL while untrusted: ` | the URL (private) | no | Misleading and over-redacted. The guard is `let engine = Self.engine, engine.trust == .trusted`, so it also fires when `Self.engine` is nil (the static handoff not done) and when trust is `revoked`, and the text says "untrusted" for all. A URL opened at the very first moment of launch also hits it: `Engine.trust` starts as `.untrusted` until the first trust reading. Carries no trust value and no number. Never persisted. |
| AppDelegate.swift:42 | events | notice (EventLog default `.default`) | `url <kind>`, e.g. `url switchToNumber 9 display <key>` | none | yes | Correct and the only slice line that reaches the file. Gap: it does not say that a `display` query item was present but unparsable (`SwitchURL.display(in:)` returns nil), see gap 07. |

### Adjacent logs the slice's actions trigger (outside the slice, listed for context)

| file:line | category | level | text | day file? | problem |
|---|---|---|---|---|---|
| SingleInstance.swift:15 | launch | notice | `another instance is running; asked it to show itself` | no | This is the second copy's own process. Fine, but it is the only trace of the hand-over on that side. |
| TCCAccessibilityEntryResetter.swift:19 | setup | notice | `reset the Accessibility entry` | no | Logged right after `Process.run` returns: the process is not waited for, its exit status is never read, so a `tccutil` that exits non-zero is logged as a success. |
| TCCAccessibilityEntryResetter.swift:21 | setup | error | `tccutil could not run: <localizedDescription, public>` | no | Error logged without type and code (the repo's own `LiveSettingsFile.log` pattern writes type + code public, text private). `localizedDescription` can hold a path. |
| Engine+Termination.swift:19 | termination | notice | `quit restores unfinished at the timeout; terminating` | no | Matters (windows left parked), but never persisted. No line says the quit finished normally or how long it took. |
| Engine+Termination.swift:33 | termination | notice | `quit saved the arrangement of <combination> in profile <p>` | no | Fine, never persisted. |
| Engine+Trust.swift:20, 28 | trust | notice | `Accessibility granted; services start` / `Accessibility revoked; services stop` | no | Fine, never persisted. Revocation is a root cause of "windows stuck parked". |

## 3. Gaps, ordered by priority

Conventions: "day file" means written through `engine.eventLog` (`EventLog(.events)` built at `KokoSpacesApp.swift:34`), at `.notice` or above, public part only. `engine.eventLog` is `package let` on the Engine, so the three confirmation enums and `AppDelegate` can call it. A new line shape in `events` parses as `other` in the e2e oracle. Menus and alerts are per-click, so volume is rare for all of them.

### P1

**app-lifecycle-menu-setup-01** | `DeleteConfirmation.swift:14, 23` | `DeleteConfirmation.ask`
- Silent today: (a) line 14, `DeleteConfirmationModel(...)` is nil (no target display, or no destination, e.g. one workspace left) and the menu's Delete… click does nothing, no alert, no trace. (b) line 23, the owner pressed Delete but `model.isCurrent(in: engine.state)` is false because a hotkey, a `koko` command or the bar switched a display, or changed the destination, while the alert was modal. The delete is then dropped with no alert and no line.
- Bug not diagnosable today: "I confirmed Delete and the workspace is still there" (the owner switched with a hotkey while the sheet was up). The events log shows only the switch.
- Proposed lines (category `events`, via `engine.eventLog`):
  - line 14: `.notice` `delete workspace <id> not asked: no target display` or `... no destination`.
  - line 23, not current: `.notice` `delete workspace <id> display <key> dropped: shown changed` or `dropped: destination changed` (the two parts of `isCurrent`).
  - line 23 confirmed and sent: no new line needed for `engine.send` (the Engine's `delete 2 display none into auto` line follows); for the `onDelete` callback path add `.notice` `delete workspace <id> confirmed, handed to caller`.
- Private part: none (ids and display keys only, SW-28 safe; the workspace name stays out).
- Day file: yes. Volume: rare, per delete.
- Priority: P1.

**app-lifecycle-menu-setup-02** | `VariantDeleteConfirmation.swift:17-21` | `VariantDeleteConfirmation.ask`
- Silent today: after the owner pressed Delete, the guard at 19-21 drops the delete if no workspace is shown on `display` (`workspace == nil`) or `isVariant(index, named:, ofWorkspace:, shownOn:)` is false (a `koko` command moved or renamed the variant while the alert was modal). Also line 27: `engine.send(.deleteVariant)` can be refused by the core if build mode ended; the Engine line then reads `effects 0` and cannot be told from "applied, no effect".
- Bug not diagnosable today: "I pressed Delete on variant 'B' and it is still there". Nothing says that the alert's variant no longer matched.
- Proposed lines (`events`, `engine.eventLog`):
  - `.notice` `deleteVariant <index> display <key> dropped: no workspace shown` and `deleteVariant <index> display <key> dropped: variant changed while asked`.
  - Private part: the variant `name` goes private only if a line needs it (`separator " | "`); the public line does not need it.
- Day file: yes. Volume: rare.
- Priority: P1.

**app-lifecycle-menu-setup-03** | `TemplateOverwriteConfirmation.swift:17-19` (+ `Engine+Templates.swift:105-110`) | `TemplateOverwriteConfirmation.ask`, `Engine.overwriteTemplate(named:)`
- Silent today: `overwriteTemplate` returns with no trace when `state.desk.view != .building`, or `settings.overwriteTemplate` returns false (no zones on the build display, `!zones.isEmpty` fails, or the name matches no template of yours, i.e. a built-in). The owner confirmed "Overwrite" and nothing happened. On success there is also no `events` line at all: it is not an `Event`, so `process` never logs it; the only trace is the settings write, whose success is silent too (a failure is logged by `LiveSettingsFile`/`reportMirrorProblem`).
- Bug not diagnosable today: "I overwrote my template and it kept the old zones", or the reverse, a template changed and nothing says when.
- Proposed lines (`events`, `engine.eventLog`, inside `overwriteTemplate` so each branch is known):
  - `.notice` `overwriteTemplate refused: not building`
  - `.notice` `overwriteTemplate refused: no zones`
  - `.notice` `overwriteTemplate refused: no such template` (the name is typed by the owner, so it must not be in the public part)
  - `.notice` `overwriteTemplate ok zones <n> accordions <m>`
  - Private part for each: the template name (` | <name>`).
- Day file: yes. Volume: rare.
- Priority: P1.

**app-lifecycle-menu-setup-04** | `StatusMenu.swift:86-87` (+ `Engine+Menu.swift:18-35`) | Save Arrangement and Apply Saved Arrangement rows, `saveArrangementFromMenu`, `applyArrangementFromMenu`
- Silent today: the outcome of both rows is the HUD announcement. The HUD line in the log is `announce on <screen>` with the text private, and the file drops the text. A refusal's `failure.code` (e.g. `refused`) is never logged; `changeArrangement` (Engine+Settings.swift:189-194) returns only `failure.message`, so the code is lost at that point. A success of Save produces the `saveArrangement` Engine event, but nothing says it came from the menu.
- Bug not diagnosable today: "Apply Saved Arrangement did nothing" (refusal text was on the HUD for 2 s, the log keeps only `announce on <screen>`).
- Proposed lines (`events`, `engine.eventLog`, in `Engine+Menu.swift` where `reply.outcome` and `failure` are in hand):
  - `.notice` `menu saveArrangement -> ok`
  - `.notice` `menu saveArrangement -> refused <code>` (code = `failure.code`, the error code and never its message, as the socket lines do)
  - `.notice` `menu applyArrangement -> refused <code>` (needs `changeArrangement` to hand back the code too, or to log inside it)
  - `.notice` `menu applyArrangement -> ok` when `changeArrangement` returned nil.
  - Private part: `failure.message` (` | <message>`), since it can name a profile.
- Day file: yes. Volume: rare.
- Priority: P1.

**app-lifecycle-menu-setup-05** | `AppDelegate.swift:33-40` | `application(_:open:)`
- Silent today: both drops are logged only in category `url`, `.notice`, with the URL private (the line says `<private>`), and never reach the day file. The text for the second drop is wrong when `Self.engine` is nil and when trust is `revoked`. A `koko://switch?number=0`, `number=10`, `number=abc`, a `koko://Switch/` path, or a wrong scheme are all the same line.
- Bug not diagnosable today: "the bar's click did not switch" after a relaunch or after losing the Accessibility permission. In the unified log the owner sees `dropped a switch URL while untrusted: <private>` for about 16 h, and in `koko log` nothing at all, so the lost switch has no trace in the file that the spec says traces lost switches.
- Proposed lines (`events`, through `Self.engine?.eventLog`; when the engine is nil fall back to the existing Logger so the line is not lost):
  - `.notice` `url dropped: not a switch URL scheme <ok|other> host <ok|other> number <ok|missing|out of range>`
  - `.notice` `url dropped: trust <untrusted|revoked> number <n>` (n is 1...9, already validated)
  - `.error` `url dropped: no engine yet` (the nil-engine branch, which today lies under the "untrusted" text)
  - Private part: the URL, kept as now (` | <url>`), because it comes from outside koko.
- Day file: yes. Volume: rare (a few per day at most, one per bar click while untrusted).
- Priority: P1.

**app-lifecycle-menu-setup-06** | `AppDelegate.swift:41` | `application(_:open:)`, `SwitchURL.display(in:)`
- Silent today: if the URL carries `display=<garbage>`, `SwitchURL.display(in:)` returns nil (`DisplayID(key:)` fails) and the event is sent with `display: nil`, i.e. the switch lands on the target display instead of the one the bar asked for. The sent line `url switchToNumber 3` looks like a request with no display.
- Bug not diagnosable today: a bar click on the second monitor switches the first monitor, and the log says the URL had no display.
- Proposed line: `.notice` `url display key unreadable, switching the target display` in `events` through `engine.eventLog`, only when the URL has a `display` item and the key is nil. Private part: the raw value.
- Day file: yes. Volume: rare.
- Priority: P1.

**app-lifecycle-menu-setup-07** | `AppDelegate.swift:21` | `applicationShouldTerminate`
- Silent today: `guard let engine = Self.engine else { return .terminateNow }` quits with no restore if the Engine was never handed over, so any parked windows stay off-screen; and `engine.terminate` (Engine+Termination.swift:16-26) can be reached twice (menu Quit pressed again, or a logout during the wait): it overwrites `terminationReply`, schedules a second timeout without cancelling the first, and starts a second `quit()`. Neither case leaves a trace.
- Bug not diagnosable today: after a quit, windows are still parked and the log shows a normal `quit`.
- Proposed lines (`app` category is enough for the nil case; the re-entry line in `events` so it persists):
  - `.fault` `terminating without the engine; parked windows are not restored` (`Logger`, category `app`, and `EventLog` is not available there, so write through a fallback `EventLog(.events, file:)` only if the lead wants it in the file).
  - `.notice` `terminate requested again while a quit is under way` (in `events`, through `engine.eventLog`, from `AppDelegate` before `engine.terminate`; the Engine knows because `terminating` is non-nil).
- Day file: the second yes (events); the first is the rare case where no engine exists, so category `app` is the best there.
- Volume: rare.
- Priority: P1.

### P2

**app-lifecycle-menu-setup-08** | `KokoSpacesApp.swift:111`, `KokoSpacesMain.swift:12-17` | app launch line
- Silent today: `launched` has no identity, and nothing writes the start of a run to the day file. The bundle id fallback (`Bundle.main.bundleIdentifier ?? "dev.diegorv.koko-spaces"`, `KokoSpacesMain.swift:12`) is silent: an unbundled `swift run` copy silently shares the installed copy's identity, which the single-instance check relies on. When no other copy runs, `SingleInstance.launch` logs nothing either.
- Bug not diagnosable today: "which build was running when the switch got lost" (nightly vs local), "did koko restart in the night" (only the `#0` index restart hints at it in the file), "was this an unbundled run".
- Proposed line: `.notice` `app started version <wireText> pid <pid> bundled <yes|no> macOS <major.minor.patch> trust <untrusted|trusted>`. Write it through `eventLog` (the same one built at `KokoSpacesApp.swift:34`) so it reaches the file; keep the existing Logger call or replace it. Version text, pid, macOS version are public (non-sensitive). Place it after `engine.start()` or at the top of `init` before `settingsFile.load` so the settings lines that follow belong to it.
- Day file: yes. Volume: once per launch.
- Priority: P2.

**app-lifecycle-menu-setup-09** | `KokoSpacesApp.swift:41-44, 57` | `settingsFile.load`, `LiveDisplayProvider(topInset:)`
- Silent today: the load result is not logged when it succeeds. `LiveSettingsFile.load` logs only failures; the first launch without a `settings.json` (settings built from `CFPreferencesCopyAppValue` keys and written) leaves no line, nor does a normal read. `settings.barTopInset` is handed to the display provider with no trace.
- Bug not diagnosable today: "the focus border color and inset are not what I set", "settings came back at the defaults": the file could be freshly created from defaults after a set-aside, and only the earlier `.error` line (never persisted) says so.
- Proposed lines (`LiveSettingsFile.load`, category `settings`, plus the day file through `EventLog` if the lead passes it in): `.notice` `settings loaded from file`, `settings created from defaults border color <set|unset> width <n|unset> top inset <n|unset>`, `settings set aside, defaults used`. All public (flags and numbers).
- Day file: yes for `set aside` and `created` (error-grade), the `from file` line may stay `.info`.
- Volume: once per launch.
- Priority: P2.

**app-lifecycle-menu-setup-10** | `AppDelegate.swift:18-23`, `KokoSpacesApp.swift:122` | quit and termination
- Silent today: `applicationShouldTerminate` writes nothing; the menu path logs `quit from the menu` (not persisted), but a logout, a restart, `osascript quit`, or a Dock/Finder quit leave only the Engine's `#n quit` line, and the `#n quit` line can come from any of them. Completion is not logged: the reply (`replyToTermination`) does not say if the quit finished or timed out except for the timeout line (not persisted). No `applicationWillTerminate` line marks the end of a clean run, so a crash (no line) and a quit look alike.
- Bug not diagnosable today: "windows stayed parked after the Mac restarted" (was this a system shutdown that cut the quit short?).
- Proposed lines (`events`, via `engine.eventLog`): `.notice` `terminate requested by <menu|system>` (decide by a flag set by the menu's `quit` closure at `KokoSpacesApp.swift:121-125`; for the system case the quit Apple event's reason attribute may name logout/restart/shutdown, to be checked in Apple's docs, not verified here); `.notice` `terminate replied after <n> ms <finished|timeout>` (in `Engine+Termination.swift:37-43`); `.notice` `app terminating` in an `applicationWillTerminate`.
- Day file: yes. Volume: once per run end.
- Priority: P2.

**app-lifecycle-menu-setup-11** | `KokoSpacesApp.swift:93-97` | second copy's show request
- Silent today: when the request arrives and koko is already trusted, nothing happens and nothing says so (line 96 is a no-op then). When untrusted it shows the setup window with no line about the outcome. The line at 95 is not persisted, and the second copy's own line (`SingleInstance.swift:15`) is in its own process, also not persisted.
- Bug not diagnosable today: "I opened koko again and nothing came up".
- Proposed line: `.notice` `show request: setup window shown, trust <untrusted|revoked>` / `show request ignored: already trusted`, in `events` through `engine.eventLog`. The first copy's line is enough for the file.
- Day file: yes. Volume: rare.
- Priority: P2.

**app-lifecycle-menu-setup-12** | `StatusMenu.swift:40, 52, 61, 77`; `Engine+Menu.swift:6-9` | `Engine.choose` (workspace row, New Workspace, Arrange, Show All)
- Silent today: the four menu actions send an event through `engine.choose`. The Engine writes `#n <kind> ...` but unlike the URL (`url <kind>`) and the hotkey (`hotkey <kind>`) there is no input line for the menu, so a menu click cannot be told from a CLI command, a pointer click or a bar URL. The workspace row's `Toggle` also fires on a checked row (re-assert), which looks the same as a switch.
- Bug not diagnosable today: "a workspace switched by itself": the owner brushed the menu (a click on a row, a second click for a checked row).
- Proposed line: add `EventLogLine.menu(_ event:)` = `menu <kind>` (like `url`/`hotkey`) and write it in `Engine.choose` before `send(action)`. `.notice`, public (kinds, ids and numbers only). Parses as `other` in the e2e oracle.
- Day file: yes. Volume: per click.
- Priority: P2.

**app-lifecycle-menu-setup-13** | `KokoSpacesApp.swift:118-120`; `StatusMenu.swift:26, 33, 65, 90, 93, 97, 101`; `Engine+Rename.swift:10-14` | open-window menu rows
- Silent today: Accessibility, native tiling, Settings (every page), Display Settings, unavailable hotkeys and Rename… only open a window. No line says which was clicked or what it opened. `Engine.openRename` returns silently when `state.targetWorkspace` is nil (no workspace on the clicked display), so Rename… can do nothing without a trace.
- Bug not diagnosable today: "Rename did nothing", "the Settings window opened on the wrong page".
- Proposed lines (`events`, via `engine.eventLog`, written in the three closures of `KokoSpacesApp.swift:118-120`, so the views stay pure): `.notice` `menu openSetup`, `menu openSettings page <displays|hotkeys|last>`, `menu rename`; and in `openRename`: `.notice` `menu rename ignored: no workspace shown on the target display`.
- Day file: yes. Volume: per click.
- Priority: P2.

**app-lifecycle-menu-setup-14** | `DeleteConfirmation.swift:11-23`, `VariantDeleteConfirmation.swift:9-21`, `TemplateOverwriteConfirmation.swift:7-17` | three alerts
- Silent today: the alert being shown and the owner's answer (Delete/Overwrite or Cancel) leave no trace; the three alerts raise the window level and call `runModal()`, during which Engine events keep arriving (the code comments say so), so an owner can confirm a stale question.
- Bug not diagnosable today: "the delete dialog never appeared" vs "I pressed Cancel"; the order of events during the modal.
- Proposed lines (`events`, via `engine.eventLog`): `.notice` `delete asked workspace <id> display <key>` then `delete answered <confirm|cancel>`; `deleteVariant asked <index> display <key>` / `answered ...`; `overwriteTemplate asked` / `answered ...`. Names stay private (` | <name>`). Group with 01 to 03 so the answer and the outcome are consecutive.
- Day file: yes. Volume: rare.
- Priority: P2.

**app-lifecycle-menu-setup-15** | `SetupWindowController.swift:27-50`; `StatusMenu.swift:26, 33` | setup window open and close
- Silent today: the window opens at launch when untrusted (line 35), from the menu (`show()` via `openSetup`), and on a second copy's request, and it closes on the grant (line 33) or by hand; no line says any of this. A hand close (the red button) is not observed at all (no `windowWillClose`).
- Bug not diagnosable today: "the setup window never showed" at first launch; "was the window closed by the grant or by me".
- Proposed lines (`events` through `engine.eventLog`, `.notice`): `setup window shown from <launch|menu|second copy> trust <untrusted|revoked>`, `setup window closed by <grant|user>` (the user case through an `NSWindow.willCloseNotification` observer or `NSWindowDelegate`). Public.
- Day file: yes. Volume: rare.
- Priority: P2.

**app-lifecycle-menu-setup-16** | `SetupWindowView.swift:53-72` | setup buttons
- Silent today: `Open System Settings` calls `NSWorkspace.shared.open(url)`, which returns a `Bool` (false when the URL could not be opened) that is ignored; line 54's `guard let url` is unreachable for a constant string. `Reveal in Finder` has no result. `Reset entry…` alert's answer (Reset or Cancel) is not logged; the reset's own result is logged in `TCCAccessibilityEntryResetter` (see 17).
- Bug not diagnosable today: "the button did not open System Settings" (the `x-apple.systempreferences` URL form changes between macOS versions).
- Proposed lines (category `setup`, `.notice`; add `EventLog` if the lead wants the file): `setup open System Settings -> opened|failed`, `setup reveal in Finder`, `setup reset entry asked`, `setup reset entry cancelled`. Public.
- Day file: yes for the failure, the rest `.info`. Volume: rare.
- Priority: P2.

**app-lifecycle-menu-setup-17** | `TCCAccessibilityEntryResetter.swift:18-21` (called from `SetupWindowView.swift:63`) | `resetEntry`
- Silent today: the process is not waited for (SW-3) and its exit status is never read, yet `reset the Accessibility entry` is logged as if it succeeded; the error line has no type and code.
- Bug not diagnosable today: "I pressed Reset and the permission is still listed", with a log that says it reset.
- Proposed lines (`setup`): `.notice` `tccutil reset started pid <pid>`; on exit (use `Process.terminationHandler`): `.notice` `tccutil exited status <n>` or `.error` for non-zero; replace the error line with `tccutil could not run: <type> <code>` (type and code public, text private).
- Day file: yes if routed through `EventLog`. Volume: rare.
- Priority: P2.

**app-lifecycle-menu-setup-18** | `DebugMenu.swift:25-27`; `Sources/KokoPlatform/Debug/DebugProbes.swift:50-135` | Register hotkeys, Listen to the mouse, Move the front window
- Silent today: `DebugProbes` has no logger. A probe's failure shows only on the HUD (`announce on <screen>`, text private and dropped from the file): `HotkeyError.registrationFailed(status)`'s OSStatus, the mouse tap's thrown error (`catch` at line 84 discards it), `AccessibilityError` from `setPosition`, `windowListUnavailable`, `noFrontWindow`. The silent returns at 51, 77, 99 (untrusted or probe already running) leave nothing. The last `catch` at 131 is empty.
- Bug not diagnosable today: "the platform check said the hotkey did not register" with no OSStatus in the log.
- Proposed lines (new category `debug-probe` or `app`, `.notice`; `.error` for failures): `probe registerHotkeys <name> failed status <OSStatus>`, `probe listenToTheMouse failed <error type> <code>`, `probe moveTheFrontWindow failed <AccessibilityError case>`, `probe <name> started` / `ended`, `probe <name> ignored: untrusted|already running` (.debug). Public: names are the fixed hotkey names.
- Day file: only if routed through `EventLog`; low value for the file, the owner uses it for hand checks.
- Volume: rare.
- Priority: P2.

### P3

**app-lifecycle-menu-setup-19** | `SetupWindowController.swift:47-49`, `DeleteConfirmation.swift:22`, `VariantDeleteConfirmation.swift:18`, `TemplateOverwriteConfirmation.swift:16` | `NSApp.activate()`
- Silent today: `NSApp.activate()` can be refused (SW-17 says so) and returns nothing; the window is ordered front regardless, but the key/active outcome is unknown. A modal alert that is up but not key blocks input the owner cannot see.
- Proposed line: `.debug` `activate: app active <bool> window key <bool>` in category `app`, read after `makeKeyAndOrderFront`; for the alerts, log level and key state before `runModal()`.
- Day file: no. Volume: per window open.
- Priority: P3.

**app-lifecycle-menu-setup-20** | `SetupWindowController.swift:30-38` | `watchTrust`
- Silent today: the branch picks "close on grant", "show on the first untrusted value", and "do nothing on a later revocation" without a line. `guard let self else { return }` ends the task silently when the controller is gone (cannot happen in the app, it lives with it).
- Proposed line: `.debug` `setup trust <untrusted|trusted|revoked> first <bool> -> <show|close|none>`. Category `app`. Day file: no (trust changes already have `Engine+Trust` lines). Volume: per trust change.
- Priority: P3.

**app-lifecycle-menu-setup-21** | `KokoSpacesApp.swift:74-79`, `StatusMenu.swift:19-110` | status menu model rebuilds
- Silent today: why a row is disabled (`canSwitch` is `trust == .trusted`), which warning rows show, and whether the Debug rows show (`showsDebug`, from Option held at open) are not recorded. The `body` runs often and must not log.
- Proposed line: `.debug` `status menu model trust <t> canSwitch <b> rows <n> unavailable hotkeys <n> debug <b>` in the `compute` closure of `StatusMenuStore` (Platform) or the closure at `KokoSpacesApp.swift:74`, only when the model changed (`StatusMenuStore.swift:25`). Category `app`. Day file: no.
- Volume: per change of the model, not per frame.
- Priority: P3.

**app-lifecycle-menu-setup-22** | `AppDelegate.swift` (missing hooks) | `NSApplicationDelegate`
- Silent today: no `applicationDidFinishLaunching`, `applicationShouldHandleReopen` (a Dock or `open -a koko` on a running copy), `applicationDidBecomeActive`/`ResignActive`, `applicationDidChangeScreenParameters`, `applicationWillTerminate`. Activation changes of koko itself and reopens leave nothing; koko is "the active app while a workspace shows no window" (KokoSpacesApp.swift:130).
- Proposed lines: `.debug` `app became active` / `resigned active`, `.notice` `app reopened`, in category `app`; `applicationWillTerminate` is in gap 10. Day file: no, except the reopen.
- Volume: per activation change (could be frequent while koko is the frontmost app; keep at `.debug`).
- Priority: P3.

## 4. Cross-cutting notes for the lead

- The shell is silent except for 5 lines, and only one reaches the file. The most useful single change is a small helper the app code can call, e.g. `engine.eventLog.log(EventLogLine.app("..."))` or `Engine.note(_:private:)`, so a UI file does not build its own `Logger`. `engine.eventLog` is already `package` and reachable from `AppDelegate`, the confirmation enums and the closures in `KokoSpacesApp`.
- Pattern to copy: `url <kind>` and `hotkey <kind>` are "input" lines, `#n <kind>` is the handled line. Add `menu <kind>` (gap 12) and a family for refusals, e.g. `<action> refused <reason>` / `<action> dropped: <reason>`, with a code or reason word and never the message (as the socket lines do).
- All three confirmation alerts share one shape: build model, `runModal`, re-check, send. One helper that logs `asked`, `answered` and `dropped: <why>` would cover 01, 02, 03 and 14 together.
- `effects 0` in the `#n` line cannot tell "the core refused" from "applied with nothing to do". Core refusals are invisible (KokoCore may not log, ADR-0002); if the lead wants them, the Engine can log `effects 0` at `.notice` for user-intent events or compare `state` before and after.
- Several non-`Event` Engine actions (`overwriteTemplate`, `openRename`, `confirmRename`, `changeArrangement`, settings writes) bypass `process`, so they never get the per-event line. They are the place where "did the owner's action reach koko" is lost.
- Not worth a line: `StatusMenuLabel` (a pure view, its body runs on every state change), `DebugMenu`'s tracked-window rows (display only), the empty `.commands { CommandGroup(replacing: .appTermination) {} }` at `KokoSpacesApp.swift:132` (a swallowed ⌘Q cannot be hooked from SwiftUI; the behaviour is documented in the comment).
- `launched` is used twice with two meanings (`KokoSpacesApp.swift:111` app start, and the Engine's `launched` event). Rename the app line when gap 08 is done, so `koko log` and `log show` greps do not mix them.
- Privacy: nothing in the slice leaks. The over-redaction is the dropped-URL lines (public classification needed) and the HUD text of arrangement refusals (code needed). The three alert names (workspace, variant, template) must stay in the private part.
- Level of the "launched" and quit lines is right (`.notice`); they only need to go through `EventLog` to reach the file. Per-click lines are rare, so `.notice` costs nothing against the 100 MB cap.
