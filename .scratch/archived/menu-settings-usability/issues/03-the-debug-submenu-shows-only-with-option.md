# 03: The Debug submenu shows only while ⌥ is held

**What to build:** The status menu shows the Debug submenu, and the separator above it, only when ⌥ is held as the menu opens. Without ⌥ the menu ends with Settings… and Quit koko.spaces. What Debug holds and how it behaves do not change.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Why: Debug lists every tracked window's title (a browser tab's title can name a person or a page) in every menu, and its probes are developer tools. `docs/spec/menu-bar-and-login.md` (Out of scope) kept it in every build because MVP 01 Issue 06 put it there; this spec amends that line.
- The menu is a SwiftUI `MenuBarExtra` with `.menuBarExtraStyle(.menu)` (`KokoSpacesApp.swift`), not an `NSMenu` koko builds, so `NSMenuItem.isAlternate` is not at hand. Discovery first: find how this app can know ⌥ was held when the menu opened (for example `NSEvent.modifierFlags` read when the menu's content is built, or a `NSMenu` delegate reached from the status item) and check, on this Mac, that the body is built again on each open. If no reliable way exists, stop and ask the owner; do not swap in another hiding scheme (a setting, a build flag) without asking.
- Whether Debug shows is a `StatusMenuModel` input (for example `showsDebug: Bool`), so the item list stays tested in the core; the platform side only reads ⌥.
- e2e: the scenarios find tracked windows through `koko state` (`e2e/scenarios/fixtures.ts`, `tracked`), not through the menu. `e2e/src/drivers/desktop.ts` `parseMenu` still parses Debug rows into `menu.tracked`; with Debug hidden that list is empty in a live snapshot. Check that nothing outside its own tests reads `menu.tracked`; if nothing does, leave the parser as is and say so in the delivery.
- `docs/manual-checks.md` and the platform check (MVP 01 Issue 07) used the Debug list: a manual check that opens Debug gains "hold ⌥ while opening the menu".
- Update the menu order paragraph and the two Debug sections of `docs/spec/menu-bar-and-login.md`, and remove the Out of scope line.
- No `E2E:` line: nothing moves on the desk.

- [x] Test first, in `Tests/KokoCoreTests/StatusMenuModelTests.swift`: without ⌥ the items end with `.settings, .quit`; with ⌥ they end with `.settings, .debug, .quit`.
- [x] Discovery recorded: how ⌥ is read and that it is read again on each open.
- [ ] By hand: the menu opened by a click has no Debug; opened with ⌥ held it has Debug with its tracked windows and probes.
- [x] `docs/spec/menu-bar-and-login.md` and any manual check that opens Debug updated.
- [x] The typecheck check and the full suite pass, and `cd e2e && bun test` passes.

## Comments

- 2026-11-29, branch `issue/03-the-debug-submenu-shows-only-with-option`: docs(menu-settings-usability): Issue 03 discovery; feat: the status menu model lists Debug only when asked to; feat: read whether ⌥ is held each time a menu opens; feat: the status menu shows Debug only while ⌥ is held as it opens; docs: the menu spec says Debug shows only while ⌥ is held; docs(menu-settings-usability): Issue 03 review; docs: a manual check for the ⌥-only Debug submenu and its probes. Deliver: shipped without a re-review: docs/manual-checks.md, docs/spec/menu-bar-and-login.md. Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit, both fixed in docs. - Finding 1 (minor, OptionKeyAtMenuOpen.swift:33-36, wasHeld resets on didEndTracking before AppKit sends the chosen probe's action): fixed as the finding asks, by adding the probe click to the owner's hand check. New manual check 19 in docs/manual-checks.md runs criterion 3 (a plain click shows no Debug; a ⌥-click shows Debug with its windows and probes). It also chooses "Move the front window" from the ⌥-opened menu and reads the HUD, and says what to record if nothing happens. The Debug section of docs/spec/menu-bar-and-login.md links to it. The code is unchanged: moving the reset is the fallback for a failure nobody has seen yet, so it was not patched speculatively. - Finding 2 (nit, menu-bar-and-login.md:80, stale evidence ranges): fixed. The ranges now read StatusMenuModel.swift:238-250, :251-270 and :262-267 (the profile items). - e2e: parseMenu in e2e/src/drivers/desktop.ts is left as it is. Only its own test (desktop.test.ts) reads menu.tracked. Checks: scripts/lint.sh exit 0. No test file covers the changed docs. Not checked: whether a Debug probe still runs after the menu closes. That needs the owner's manual check 19. If it fails, the ⌥ reset has to wait until the action is sent. Tests: exit=0 at 476536f0 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/menu-settings-usability/03-deliver.log). Reviews: round 1: APPROVED (.scratch/menu-settings-usability/work/03/review.md, by claude).
