# 03: The Debug submenu shows only while ⌥ is held

**What to build:** The status menu shows the Debug submenu, and the separator above it, only when ⌥ is held as the menu opens. Without ⌥ the menu ends with Settings… and Quit koko.spaces. What Debug holds and how it behaves do not change.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: Debug lists every tracked window's title (a browser tab's title can name a person or a page) in every menu, and its probes are developer tools. `docs/spec/menu-bar-and-login.md` (Out of scope) kept it in every build because MVP 01 Issue 06 put it there; this spec amends that line.
- The menu is a SwiftUI `MenuBarExtra` with `.menuBarExtraStyle(.menu)` (`KokoSpacesApp.swift`), not an `NSMenu` koko builds, so `NSMenuItem.isAlternate` is not at hand. Discovery first: find how this app can know ⌥ was held when the menu opened (for example `NSEvent.modifierFlags` read when the menu's content is built, or a `NSMenu` delegate reached from the status item) and check, on this Mac, that the body is built again on each open. If no reliable way exists, stop and ask the owner; do not swap in another hiding scheme (a setting, a build flag) without asking.
- Whether Debug shows is a `StatusMenuModel` input (for example `showsDebug: Bool`), so the item list stays tested in the core; the platform side only reads ⌥.
- e2e: the scenarios find tracked windows through `koko state` (`e2e/scenarios/fixtures.ts`, `tracked`), not through the menu. `e2e/src/drivers/desktop.ts` `parseMenu` still parses Debug rows into `menu.tracked`; with Debug hidden that list is empty in a live snapshot. Check that nothing outside its own tests reads `menu.tracked`; if nothing does, leave the parser as is and say so in the delivery.
- `docs/manual-checks.md` and the platform check (MVP 01 Issue 07) used the Debug list: a manual check that opens Debug gains "hold ⌥ while opening the menu".
- Update the menu order paragraph and the two Debug sections of `docs/spec/menu-bar-and-login.md`, and remove the Out of scope line.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/StatusMenuModelTests.swift`: without ⌥ the items end with `.settings, .quit`; with ⌥ they end with `.settings, .debug, .quit`.
- [ ] Discovery recorded: how ⌥ is read and that it is read again on each open.
- [ ] By hand: the menu opened by a click has no Debug; opened with ⌥ held it has Debug with its tracked windows and probes.
- [ ] `docs/spec/menu-bar-and-login.md` and any manual check that opens Debug updated.
- [ ] The typecheck check and the full suite pass, and `cd e2e && bun test` passes.

## Comments
