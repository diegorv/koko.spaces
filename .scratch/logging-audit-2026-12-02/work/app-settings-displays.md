# Logging audit: app-settings-displays (Sources/KokoSpaces)

## 1. Files read

| File | Lines |
| --- | --- |
| Sources/KokoSpaces/SettingsWindowView.swift | 330 |
| Sources/KokoSpaces/SettingsWindowController.swift | 53 |
| Sources/KokoSpaces/SettingsNavigation.swift | 13 |
| Sources/KokoSpaces/HotkeyRecorder.swift | 26 |
| Sources/KokoSpaces/DisplaysPageView.swift | 532 |

All five read in full (954 lines). To judge what is already traced downstream I also read, outside the slice: Sources/KokoPlatform/Engine/Engine+Settings.swift, Engine+Command.swift, LoginItem/LaunchAtLogin.swift, Hotkeys/HotkeyService.swift (wanted/apply), KokoCore/Hotkeys/HotkeyRow.swift (`recording`), Engine/EventLogLine.swift (headers).

Key facts about the slice:
- There is not one `Logger`, `EventLog`, `print` or `NSLog` call in these five files. The slice has zero log calls.
- Every user action in the slice calls an Engine method directly: `engine.setBarTopInset`, `setFocusBorderColor`, `setFocusBorderWidth`, `setAccordionPadding`, `setHotkeys`, `restoreDefaultHotkeys`, `restoreDefaultAppearance`, `beginHotkeyRecording`, `endHotkeyRecording`, `changeProfile`, `changeArrangement`, and `launchAtLogin.setEnabled`. None of these Engine setters logs a success or a refusal (Engine+Settings.swift). `changeProfile` and `changeArrangement` go through `commandReply` (Engine+Command.swift), which returns a failure message but does not log it. These calls pass `app: ""`, so the socket log (category `socket`) never sees them.
- A successful profile or arrangement change does reach the day file, but only as the generic Engine `events` line (`displayProfilesChanged`, `saveArrangement`, `applyArrangement`, etc.). That line does not say it came from the Settings window or which control. A change to hotkeys, focus border, bar top inset or accordion padding writes `settings.json` through `writeSettings` and leaves no day-file trace. Accordion padding also sends `.setAccordionPadding`, which gets a generic events line.

## 2. Existing logs

No log call exists in the slice. Rows for logs reached from the slice's actions (outside the slice, listed so the lead sees what is and is not covered):

| file:line | category | level | public | private | reaches day file? | problem |
| --- | --- | --- | --- | --- | --- | --- |
| (none in slice) | | | | | | See section 3: every action and refusal in the slice is silent. |
| Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:54 (from SettingsWindowView.swift:108) | login-item | .error | `register`/`unregister failed: <localizedDescription>` | none | no (bare Logger) | Never persisted although it explains a Launch at login box that did not change. No error code or domain (the text is public, so a path could leak; a code would be safer and more useful). Success and the resulting status are not logged. |
| Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:39 (from every `writeSettings`, called by the Settings setters) | variant-recovery | .error | `Settings write failed. Check settings.json access and retry. (error <code>)` | none | no (bare Logger) | Fires for any failed Settings-window write, but the category says nothing about which setting (the `fields` set is not logged) or that it came from the Settings window. Never reaches the day file. |
| Sources/KokoPlatform/Settings/LiveSettingsFile.swift:173 (the write error) | settings | .error | `settings not written: <type> <code>` | error text private | no | Hotkey, border, padding or profile edits can all fail here without the field name. Never persisted. |

## 3. Gaps, ordered by priority

Conventions: "day file: yes" means the line must go through `EventLog` at .notice or above (the `events` or `socket` category, or a new category the lead adds, for example `settings`). `Origin` below means the Settings window path (`app: ""`). Display ids (`<uuid>#<index>`) are public in existing event lines (EventLogLine.swift), so they are public here too. Display names, profile names, slot names and the text the user typed are private (SW-28).

### P1

**app-settings-displays-01**
- File:line: Sources/KokoSpaces/DisplaysPageView.swift:393-399 (`changeProfile(_:from:)`). Callers: 84 (profile picker), 123 (Remove Name), 147 (rename), 363 (Add Profile), 374 (Remove profile), 456 (Add rule from the sheet).
- Silent today: `engine.changeProfile` returns a refusal string (for example "profile X already exists", "no display matches", a stale active profile). The view shows it in red under the control until the next click, then drops it. It is not logged, not in the day file, and not in `koko log`. The same refusal from `koko profile` goes through the socket and is logged there; from the Settings window it is invisible. Nothing records the action when it succeeds either (only the generic `displayProfilesChanged` event line, without origin).
- Bug that cannot be diagnosed today: "I added a profile / named my display / switched profile in Settings and nothing happened". The red text was cleared by the next click, and afterwards there is no way to tell whether the Engine refused, the click never fired (the Add button is disabled for an empty name), or the Task result landed on a view that had already gone away (see -02 note).
- Proposed lines (preferably inside `Engine.changeProfile`, where the failure code is known, with a `from` label passed by the view; otherwise at line 396-399):
  - Refusal: category `events` (or `settings`), .notice, public `settings refused profile change=<add|use|remove|renameRule|removeRule|addRule> from=<picker|add|remove|name|arrangement> code=<failure.code>`; private `<failure.message>` (it names profiles and slots the user typed).
  - Success: category `events`, .notice, public `settings profile change=<kind> from=<control> active=<none|set>`; private `profile=<name> slot=<slot>`.
- Day file: yes, both.
- Volume: rare (per user click, a few per minute at most).
- Priority: P1.

**app-settings-displays-02**
- File:line: Sources/KokoSpaces/DisplaysPageView.swift:404-412 (`changeArrangement(_:inProfile:from:)`). Callers: 248 (Apply), 265 (Save), 285 (Replace, after confirm), 289 (Remove, after confirm).
- Silent today: the refusal string, including the guarded "the active profile is now X, not Y; nothing changed" refusal (Engine+Settings.swift:~204) and a revision or not-ready refusal, shows in red and is lost. A successful Apply re-places windows (a big effect) with only the generic `applyArrangement` events line and no origin or combination.
- Bug that cannot be diagnosed today: "Apply Arrangement did not move my windows". No line tells whether Apply was refused (not trusted, not ready, stale profile, unknown combination), accepted and a no-op, or never clicked. Same for "Save/Replace did not stick".
- Proposed lines (in `Engine.changeArrangement`, or at the call site):
  - Request: category `events`, .notice, public `settings arrangement action=<save|apply|remove> from=<arrangement|removeArrangement> combination=<displayIDs joined>`; private `profile=<name>`.
  - Refusal: .notice, public `settings refused arrangement action=<..> code=<failure.code>`; private `<failure.message>`.
- Day file: yes.
- Volume: rare.
- Priority: P1.
- Note: the unstructured `Task { }` at 395 and 407 is not stored. If the Settings window closes while the Engine call is running, `refusal = ...` is set on a view that is gone, so the refusal is lost. Logging in the Engine (not the view) covers this.

**app-settings-displays-03**
- File:line: Sources/KokoSpaces/DisplaysPageView.swift:283-284 (Replace confirmation button).
- Silent today: `guard now.combination == combination, now.profile == profile else { return }`. When a display was connected or the profile switched while the alert was open, the user confirmed Replace and nothing happens, with no message and no log.
- Bug: "I confirmed Replace arrangement and it did not save". The comment explains why the guard exists, but nothing says it fired.
- Proposed line: category `events`, .notice, public `settings replace arrangement dropped: connected combination or profile changed while asked (combination was=<ids> now=<ids> profileChanged=<bool>)`.
- Day file: yes.
- Volume: rare.
- Priority: P1.

**app-settings-displays-04**
- File:line: Sources/KokoSpaces/DisplaysPageView.swift:146 (name field commit), 151 (Remove Name), 160 (Name This Display), 252 (Replace), 258 (Remove), 306 (Remove on another arrangement).
- Silent today: `guard let profile = model.activeProfile else { return }` / `current.profile`. With no active profile (possible after the active profile is removed) the click or the committed name is dropped with no trace. Of these, only the Replace/Remove/Name This Display buttons are disabled by the model; the name field commit at 146 and Remove Name at 151 are not.
- Bug: "I renamed my display in the Settings name field and it reverted". With no active profile the commit returns silently.
- Proposed line: category `events`, .notice, public `settings action dropped: no active profile control=<name|removeName|nameDisplay|replace|remove|removeOther>`. One entry for all six sites; use a small helper that logs and returns the profile or nil.
- Day file: yes.
- Volume: rare.
- Priority: P1.

**app-settings-displays-05**
- File:line: Sources/KokoSpaces/SettingsWindowView.swift:125 (bar top inset), 270 (focus border width), 283 (accordion padding); the guards are in Engine+Settings.swift:14, 24, 33 (outside slice, referenced here because the slice's comments name them at 122, 267, 280).
- Silent today: the Engine refuses a negative, non-finite or out-of-range value with a bare `guard ... else { return }`. The TextField still shows the typed text until the view is rebuilt, and the stepper just does not move. There is no refusal text and no log. Typing a non-number never reaches the setter (the `format: .number` parse fails without a call), so that case cannot be logged from here.
- Bug: "I set accordion padding to -4 / 1e9 and it shows -4 but nothing changed / nothing was saved".
- Proposed lines:
  - Refusal (in the Engine setters): category `events` (or `settings`), .notice, public `settings refused <barTopInset|focusBorderWidth|accordionPadding> value=<v> (kept <current>)`.
  - Success: .notice, public `settings <key> <old> -> <new>` (see -12, which covers every setting change).
- Day file: yes.
- Volume: refusal rare; a held Stepper repeats about 10 per second, so successes need a note (see -12).
- Priority: P1.

**app-settings-displays-06**
- File:line: Sources/KokoSpaces/SettingsWindowView.swift:262 (`Self.color(of: picked).map { engine.setFocusBorderColor($0) }`), 323-329 (`color(of:)`).
- Silent today: a picked colour that does not convert to sRGB (the `guard let srgb = NSColor(cgColor:)?.usingColorSpace(.sRGB)` returns nil) is ignored: the picker shows the new colour and the border does not change. The comment says this is deliberate, but there is no trace.
- Bug: "I picked a colour in Appearance and the border stayed the same".
- Proposed line: category `settings` (or `events`), .notice, public `focus border colour ignored: does not convert to sRGB (space=<colorSpace name>)`.
- Day file: yes.
- Volume: rare. Note: the ColorPicker panel calls `set` continuously while dragging (per mouse move). Only the failure line is .notice; the per-change line must be .debug (see -16).
- Priority: P1.

**app-settings-displays-07**
- File:line: Sources/KokoSpaces/HotkeyRecorder.swift:15-19 (`NSEvent.addLocalMonitorForEvents`).
- Silent today: the API returns nil when the monitor cannot be created. `monitor` is then nil, but SettingsWindowView has already called `engine.beginHotkeyRecording()` (SettingsWindowView.swift:216), which unregisters every koko hotkey, and the row shows "Press keys". Nothing arrives, and no trace explains why. Also a recording that never ends leaves all hotkeys unregistered.
- Bug: "All my koko hotkeys stopped working after I opened Settings > Hotkeys" or "recording does nothing".
- Proposed line: category `hotkeys`, .error, public `hotkey recording monitor not created; hotkeys stay unregistered until recording stops`. Day file: yes (needs the EventLog path or a new category).
- Volume: rare.
- Priority: P1.

**app-settings-displays-08**
- File:line: Sources/KokoSpaces/SettingsWindowView.swift:220 (`.refused(let message)`), recorded from HotkeyRow.recording (HotkeyRow.swift:66-96).
- Silent today: a refused recording ("A hotkey needs ⌃ or ⌥", "<keys> is already used by <row>", "That key cannot be a hotkey", ⌘-only) is only shown in red under the row until the next recording, never logged.
- Bug: "I tried to rebind ⌃⌥N and it kept the old one": no record of what was pressed and why it was refused.
- Proposed line: category `hotkeys`, .notice, public `hotkey recording refused row=<HotkeyRow id> keys=<recorded keys name> reason=<unbindable|noModifier|commandOnly|boundTwice|noKey> holder=<row id|none>`. Hotkey combinations are keys, so public per SW-28. No private part.
- Day file: yes.
- Volume: rare.
- Priority: P1.

**app-settings-displays-09**
- File:line: Sources/KokoSpaces/SettingsWindowView.swift:108 (`launchAtLogin.setEnabled($0)`), 114 (`openLoginItemsSettings`).
- Silent today: `LaunchAtLogin.setEnabled` logs only an error, never persisted. After a successful `register()` macOS may report `requiresApproval`, so the box stays unchecked ("the box shows what macOS reports, not what was clicked", comment at 107). The click, the requested state and the resulting status are not logged.
- Bug: "I ticked Launch at login and it did not stick / koko did not start after reboot". No line says whether register was called, whether it threw, or what macOS reported afterwards.
- Proposed line (in `LaunchAtLogin.setEnabled`, after `refresh()`): category `login-item`, .notice, public `launch at login requested=<on|off> result=<ok|failed code=<n>> status=<enabled|requiresApproval|notRegistered|notFound>`. Also add the error code to the existing error at LaunchAtLogin.swift:54.
- Day file: yes, which means routing it through `EventLog` or a new day-file category.
- Volume: rare.
- Priority: P1.

### P2

**app-settings-displays-10**
- File:line: Sources/KokoSpaces/SettingsWindowView.swift:213-233 (`startRecording`, `stopRecording`), callers at 51-56, 160, 205, 223.
- Silent today: recording unregisters every koko hotkey (`beginHotkeyRecording`) and `stopRecording` registers them again. Which path ended the recording is not recorded: key press (223), second click (205), window resigned key (51-53), view disappeared (54), page changed (56), Restore clicked (160). `stopRecording` returns silently when not recording.
- Bug: "hotkeys stay dead after I opened Settings and clicked away". A line showing recording began but never ended would pinpoint it.
- Proposed lines: category `hotkeys`, .notice, public `hotkey recording started row=<row id>` and `hotkey recording ended row=<row id> reason=<press|click|resignKey|disappear|pageChange|restore>`. `stopRecording` takes a `reason` parameter.
- Day file: yes.
- Volume: rare (a few per Settings visit).
- Priority: P2.

**app-settings-displays-11**
- File:line: Sources/KokoSpaces/SettingsWindowView.swift:219 (`engine.setHotkeys(hotkeys)`), 168 (`restoreDefaultHotkeys`), 295 (`restoreDefaultAppearance`).
- Silent today: a recorded hotkey is accepted and written, and after the confirmation Restore Default Hotkeys / Restore Defaults overwrite settings. There is no line for the old or new combination. `setHotkeys` also guards `problem == nil` silently (Engine+Settings.swift:43, cannot normally fail because `recording` checked it).
- Bug: "my hotkey changed by itself" / "my border width reset"; no record of when or from where.
- Proposed lines: `hotkeys` category, .notice, public `hotkey set row=<row id> keys=<name>`, `hotkeys restored to defaults`, `appearance restored to defaults (focusBorderWidth <old> -> <new>, accordionPadding <old> -> <new>)`. The restore lines are worth noting as destructive actions.
- Day file: yes.
- Volume: rare.
- Priority: P2.

**app-settings-displays-12**
- File:line: SettingsWindowView.swift:125 (bar top inset), 248 and 251 (focus border toggle), 262 (colour), 270 (width), 283 (padding).
- Silent today: every accepted setting change writes `settings.json` and applies live (border, accordion layout), with no line saying which key changed, from and to. A failed write is logged in `settings`/`variant-recovery` without the key.
- Bug: "the border/padding was different yesterday". No history of changes.
- Proposed line: category `settings` (or `events`), .notice, public `settings changed key=<barTopInset|focusBorderOn|focusBorderColor|focusBorderWidth|accordionPadding> from=<old> to=<new>`. Colour as `#RRGGBBAA` (not sensitive). Colour changes while dragging in the panel use .debug (-16); only the toggle and a settled colour need .notice. Stepper auto-repeat is up to about 10 per second, so either log at .info for numbers or coalesce.
- Day file: yes for the toggle and numbers; the continuous colour stream only at .debug.
- Volume: per user click; stepper hold up to ~10 per second.
- Priority: P2.

**app-settings-displays-13**
- File:line: Sources/KokoSpaces/SettingsWindowController.swift:28-38 (`show(page:)`), 40-52 (`makeWindow`).
- Silent today: opening Settings (menu or the status menu's unavailable-hotkeys row), creating the window, choosing the page, activation and ordering front are not logged. `NSApp.activate()` can be refused (the comment says so) and the result is never checked.
- Bug: "I clicked Settings and no window appeared" or "it appeared behind other apps". No line shows whether `show` ran, whether the window was created or reused, or whether it became key.
- Proposed lines: category `app`, .notice, public `settings window shown page=<general|workspaces|displays|hotkeys|appearance> created=<bool>`; then after `orderFrontRegardless`, .info public `settings window key=<isKeyWindow> appActive=<NSApp.isActive>` (the activation-refused case is the one worth seeing).
- Day file: yes for the first line.
- Volume: rare.
- Priority: P2.

**app-settings-displays-14**
- File:line: Sources/KokoSpaces/SettingsWindowController.swift (no close observer; `isReleasedWhenClosed = false` at 50), SettingsWindowView.swift:54 (`onDisappear`).
- Silent today: the window close is not observed or logged; the only close handling is an indirect `didResignKey` at 51. A close while a recording is active is covered only by that path (see -10).
- Bug: ties to "hotkeys dead after Settings".
- Proposed line: category `app`, .notice, public `settings window closed page=<page> recording=<bool>`, from a `NSWindow.willCloseNotification` observer made in `makeWindow`.
- Day file: yes.
- Volume: rare.
- Priority: P2.

**app-settings-displays-15**
- File:line: Sources/KokoSpaces/DisplaysPageView.swift:187-190 (Copy UUID).
- Silent today: `NSPasteboard.setString` returns a Bool that is ignored.
- Bug: "Copy UUID gave me nothing": the failure is invisible.
- Proposed line: category `app`, .error when it returns false, public `copy display uuid failed display=<DisplayID key>`; on success .debug `copied display uuid display=<DisplayID key>`. The UUID is part of the DisplayID key, which already appears in event lines; the pasteboard text is not logged.
- Day file: yes for the failure.
- Volume: rare.
- Priority: P2.

### P3

**app-settings-displays-16**
- File:line: Sources/KokoSpaces/DisplaysPageView.swift:159-166 (Name This Display opens the rule sheet), 451-461 (Add / Cancel of the sheet); also 343 and 351-354 (Remove profile asked, Add Profile asked), 122-124, 279-290.
- Silent today: the dialogs and the confirmations are opened, accepted or cancelled with no line. Only the final Engine call (see -01, -02) can be recorded, and a Cancel leaves no trace.
- Bug: "I answered the Remove profile prompt and the profile was still there": the line says whether the confirmation was accepted (the Engine line then follows) or cancelled.
- Proposed line: category `app`, .debug (decision trace), public `settings dialog <kind> <asked|confirmed|cancelled>` with kind from `removeProfile|addProfile|removeRule|replaceArrangement|removeArrangement|newRule|restoreHotkeys|restoreAppearance`.
- Day file: no.
- Volume: rare.
- Priority: P3 (the confirmed result is covered by -01, -02, -11).

**app-settings-displays-17**
- File:line: SettingsWindowView.swift:64 (sidebar), 56 (`onChange(of: navigation.page)`), DisplaysPageView.swift:64 (Show Workspaces), SettingsNavigation.swift:12.
- Silent today: page changes (sidebar, the Show Workspaces button, the status menu opening a page) are not traced.
- Proposed line: category `app`, .debug, public `settings page <old> -> <new> source=<sidebar|button|statusMenu>`.
- Day file: no.
- Volume: per click.
- Priority: P3.

**app-settings-displays-18**
- File:line: DisplaysPageView.swift:106 (`selected` falls back to the first display), 108-111 (map click clears `refusal`), 477-531 (`DisplayMap`).
- Silent today: a selected display that disappeared falls back to the first in reading order silently; a click on the map selects a display and clears any refusal; the empty-displays case (no connected displays) draws nothing.
- Proposed line: category `app`, .debug, public `displays page selected display=<DisplayID key> reason=<click|fallback|none connected>`.
- Day file: no.
- Volume: per click; the fallback only on a displays change.
- Priority: P3.

**app-settings-displays-19**
- File:line: SettingsWindowView.swift:221 (`.cancelled`, Esc during recording), HotkeyRecorder.swift:13-24 (`start`, `stop`, every key-down swallowed with `return nil`).
- Silent today: Esc cancels with no trace; each key press during recording is handed to `onPress` and swallowed; a second `start` replaces the first monitor silently.
- Proposed lines: category `hotkeys`, .debug, public `hotkey recording press keyCode=<n> modifiers=<flags> -> <accepted|refused|cancelled>` and `hotkey recorder monitor replaced`.
- Day file: no.
- Volume: per key press while recording; rare.
- Priority: P3.

**app-settings-displays-20**
- File:line: SettingsWindowView.swift:262 (`ColorPicker` set per drag step), 56-57.
- Silent today: each colour change from the picker writes settings; not traced.
- Proposed line: category `settings`, .debug, public `focus border colour=<#RRGGBBAA>`. Never above .debug: the system colour panel calls `set` continuously while the user drags (per mouse move).
- Day file: no.
- Volume: up to per mouse move while dragging.
- Priority: P3.

## 4. Cross-cutting notes for the lead

- The biggest structural gap: Settings-window changes go through `Engine.changeProfile`, `changeArrangement`, `setPreferredSlot` (`app: ""`) and the setters in Engine+Settings.swift, and none of them logs a refusal or an origin. The view shows the refusal in red, then it is gone. Log in the Engine methods, not in the SwiftUI views, so it survives a closed window (the `Task` at DisplaysPageView.swift:395 and 407 is unowned) and stays testable. A helper such as `Engine.logSettingsChange(kind:from:outcome:)` that writes through `EventLog` would give one format for every setting.
- `EventLogRecord.Category` currently has only `events` and `socket` for the day files. A new `settings` category (or `hotkeys`) is needed if these lines are to reach `koko log`; otherwise the choice is to put them under `events` with a `settings` prefix, which the e2e parser (e2e/src/oracles/events.ts) would have to ignore.
- Pass an `origin` (`settings-window`, `cli`, `status-menu`) down `commandReply`, so the existing Engine `events` line (`displayProfilesChanged`, `applyArrangement`, `saveArrangement`) can say who asked. Today a Settings click and a CLI call look the same.
- Refusal text from the CLI-shared resolvers can contain profile names and slot names the user typed: log the failure `code` public and the message private.
- Hotkey recording is the only place the Settings window changes global state temporarily (all hotkeys unregistered). A paired started/ended line with a reason (-10) is cheap and explains a lost-hotkey report.
- Silent no-ops in the Engine setters (`guard ... else { return }` at Engine+Settings.swift:14, 24, 33, 43) belong to another slice, but their only caller is this slice, so refusal logging is listed here (-05).
- Not checked: whether `NameField` (WorkspacesPageView.swift:410) logs or drops an empty name (it is shared with this page); the model's `disabledReason` computation in KokoCore; multi-display behavior of the Displays page (no multi-display testing noted in the owner's memory), so any log about displays on this page should state the connected count.
