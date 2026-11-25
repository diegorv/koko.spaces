# Issue 12 discovery

The window follows the setup window's shape (`SetupWindowController`, a core model beside the status menu model, SW-17). Only the differences are listed.

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift` (new): `items` (`.launchAtLogin(isChecked:)`, `.loginItemApproval` while approval is pending) from `LoginItemStatus`, and `footer` from the version; the two titles move here from `StatusMenuModel`.
- `Sources/KokoCore/SettingsWindow/AppVersion.swift` (new): short version and build read from an Info.plist dictionary (`CFBundleShortVersionString`, `CFBundleVersion`), `text` as "Version 0.1.0 (1)".
- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:74-79,92-93,112-113,149-200`: `.launchAtLogin`/`.loginItemApproval` and the `loginItem` parameter go; `.settings` ("Settings…") takes their place before Debug.
- `Sources/KokoSpaces/StatusMenu.swift:10,19,69-75`: a Settings… button with `.keyboardShortcut(",")` (⌘,) calling `openSettings`; `launchAtLogin` goes.
- `Sources/KokoSpaces/StatusMenuLabel.swift:9,14`: no `launchAtLogin` (only the model's `loginItem` needed it).
- `Sources/KokoSpaces/SettingsWindowController.swift`, `SettingsWindowView.swift` (new): one `NSWindow` hosting the view, created once and reused; `show()` activates and orders front regardless, as the setup window does.
- `Sources/KokoSpaces/KokoSpacesApp.swift:20,105-118`: builds the controller with `LaunchAtLogin` and `AppVersion(infoDictionary: Bundle.main.infoDictionary)`.
- `GLOSSARY.md` (Architecture): a "Settings window" entry.

## Plan

1. Test first `Tests/KokoCoreTests/StatusMenuModelTests.swift`: the item lists end with `.settings, .debug, .quit`; no launch-at-login rows for any status; title "Settings…"; drop `loginItem:` at every call site (also `EngineRuntimeStateTests:87`, `LiveNativeTilingDetectorTests:67`). Implement; commit.
2. Test first `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (SW-20 rows per status, titles, footer) and `AppVersionTests.swift` (dictionary rows, missing keys, the repo's `Bundle/Info.plist` read through `PropertyListSerialization`). Implement; commit.
3. `Tests/KokoPlatformTests/LaunchAtLoginTests.swift:27-45`: "the menu mirrors…" becomes "the Settings window mirrors each status the service reports" against `SettingsWindowModel`. Commit with 2 if it only compiles after it.
4. App: controller, view, menu button, root wiring, label; glossary. Targeted checks; commit.

## Prior-art tests

`StatusMenuModelTests` (login rows table), `SetupWindowModelTests`, `LaunchAtLoginTests`.

## Defaults taken

- Settings… sits where the checkbox was: after the unavailable-hotkey rows, behind a divider, before Debug and Quit.
- The approval row moves with the checkbox into the window.
- `LaunchAtLogin` keeps re-reading on menu tracking and on activation: the menu opens right before Settings… is chosen, and coming back from System Settings activates koko.
- Footer "Version 0.1.0 (1)"; a missing short version reads "unknown", a missing build is left out (`swift run` has no bundle).
- Window title "koko.spaces Settings"; centered once at creation, then reopened where the user left it.
- ⌘, works while the status menu is open (an agent app has no main menu).
- `docs/spec/menu-bar-and-login.md` is an as-built snapshot no MVP 02 Issue has updated; left as is.
- Multi-display: the window opens on the screen AppKit picks for `center()`; not display-specific, untested on several displays.

## Risks

- Window front-most behaviour, the toggle and the footer are hand checks only (SW-24).
