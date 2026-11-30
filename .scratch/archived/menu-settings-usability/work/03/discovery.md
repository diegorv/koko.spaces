# Issue 03 discovery: the Debug submenu shows only while ⌥ is held

## How ⌥ is read, and that it is read on each open

The body of a `.menu`-style `MenuBarExtra` is not known to run again on each open: it runs when an observed value changes. The evidence for that is MVP 01 Issue 07, fact 8 (`.scratch/archived/mvp-01-one-display/issues/07-*.md`). The tiling row stayed stale until koko read the setting again on `NSMenu.didBeginTrackingNotification`. So reading `NSEvent.modifierFlags` inside `StatusMenu.body` would show the ⌥ state from the last time something else changed. It would not be the state at this open.

Instead, use the pattern this Mac already confirmed for `LaunchAtLogin` and `LiveNativeTilingDetector`. An `@Observable` object listens for `NSMenu.didBeginTrackingNotification`. On each one it reads ⌥ (`NSEvent.modifierFlags.contains(.option)`, the current hardware state, which works while koko is not active). On `NSMenu.didEndTrackingNotification` it goes back to false. The menu body reads that flag, so the change runs the body again. At the release gate the tiling row was added this way as the menu opened (Issue 29, `.scratch/archived/mvp-01-one-display/issues/29-*.md`), so a row inserted on begin tracking does show in the open menu. Issue 29's cut-off comes from the menu width being fixed before a long row arrives. "Debug" is shorter than rows already in the menu, so this Issue does not hit it.

Going back to false at end tracking means a plain click never lays Debug out and then removes it.

## Files that change

- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:215-218,267`: new input `showsDebug: Bool = false`. The items end with `.settings, .debug, .quit` only when it is true, else with `.settings, .quit`. Update the `debug` doc (`:91`) and the order doc (`:159`).
- `Sources/KokoPlatform/Debug/OptionKeyAtMenuOpen.swift` (new): `@MainActor @Observable` with `wasHeld`, an injected `appCenter` and `isOptionDown`, shaped like `LaunchAtLogin` (`Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:13-41`).
- `Sources/KokoSpaces/StatusMenu.swift:7-20`: takes the object and passes `showsDebug: optionKey.wasHeld`.
- `Sources/KokoSpaces/KokoSpacesApp.swift:15,71,107`: creates the object once and hands it to `StatusMenu`.
- `Tests/KokoCoreTests/StatusMenuModelTests.swift:98,115,159,202,209,371,391`: the default model now ends `.settings, .quit`. Add the with/without ⌥ test.
- `Tests/KokoPlatformTests/OptionKeyAtMenuOpenTests.swift` (new): begin tracking with ⌥ down sets true, without ⌥ sets false, end tracking sets false. Copies `LaunchAtLoginTests` (a private `NotificationCenter`).
- `docs/spec/menu-bar-and-login.md:78` (menu order), `:164-184` (two Debug sections), `:193` (Out of scope line removed).

## Plan

1. Write the model test, see it fail, add `showsDebug`, see it pass. Commit.
2. Write the platform test, see it fail, add `OptionKeyAtMenuOpen`, see it pass. Commit.
3. Wire up the app and run the typecheck. Commit.
4. Update the spec. Commit. Run the targeted checks.

## Checked, nothing to change

- `menu.tracked` is read only by `e2e/src/drivers/desktop.ts` (the parser) and `desktop.test.ts`. The parser stays as it is. In a live snapshot taken without ⌥ the list is empty.
- `docs/manual-checks.md` has no check that opens Debug (its only "debug" is a `log stream --level debug`). The platform check is archived (MVP 01 Issue 07) and is not edited.

## Risks and defaults

- From memory, not checked against Apple's docs: `didBeginTrackingNotification` is posted once per tracking session, for the root menu, not for each submenu. If it were posted when Debug's submenu opens, releasing ⌥ before hovering Debug would hide it. The hand check below would catch that.
- Any menu of koko's (a Settings picker) also posts these notifications. The flag goes true and false with it, which does no harm.
- The by-hand criterion needs the built app on the owner's desk. A dev copy of koko moves real windows, so this step does not launch one. It is left for the owner: a click opens no Debug, ⌥-click shows Debug with its windows and probes, and Debug stays while hovering it after ⌥ is let go.
