# Issue 01 discovery

No `spec.md` exists for this feature; the Issue and ADR-0010/0011 are the sources.

## Code that changes

- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:99-102`: `.switchToNumber(n, display: nil)` goes to `switchTo(number:on: targetDisplay)`. It changes to a new `switchToOwnDisplay(number:)`. `display != nil` keeps its path.
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:34-61`: `switchTo` / `pointerMove(onto:after:)`. The new rule goes here:
  - shown somewhere: `switchTo(id, on: targetDisplay)` as today, plus a pointer move onto the target display when that display already shows it (aimed at the focused window shown there, else the visible-frame centre);
  - hidden: `switchDesk(to:on: own)` + `pointerMove(onto: own)`, where own = `preferredDisplays[n]` (`WorkspaceState.swift:156`, connected only), else `parkingDisplay` of `lastFocused`'s window (`Switch.swift:325`), else `mainDisplay`.
- `switchDesk` already ends build mode on the display it changes (`endModes(changing: [display])`), so decision 6 needs no code.
- Menu rows (`.switchTo`, nil display), ⌃⌥⌘B, activations, the CLI (always names a display, `CommandResolver.swift:93`) and URLs with `display=` keep their paths untouched.

## Tests

- New core tests in `Tests/KokoCoreTests/PreferredDisplaySwitchTests.swift`, on `Fixtures.arrangementA` with `state.prefer` (`Fixtures.swift:128`; prior art `MonitorPreferenceTests`, `FocusedDisplaySwitchTests` SimulatedDesk).
- `FocusedDisplaySwitchTests` :163, :276, :369, :408, :444, :471 and the helper :520-533 send `.switchToNumber(3, display: nil)` to put hidden 3 (parked on the MacBook) on the AW2724HF. They switch by menu row (`.switchTo`, no display) instead, which still reads the focused display and keeps their intent; :163's and :276's no-display cases move to the new file; :408's "naming none" case now expects the MacBook (3's own display).
- `EngineEveryDisplayTests.swift:300` (hotkey) and `:315` (URL) both send `.switchToNumber(3, nil)` for an empty hidden 3: both now expect the main display. A new Engine test adds the preference case.

## e2e displays-01

It does expect the old rule. c1 (⌃⌥⌘5 from the MacBook expects Call there) and c8 (⌃⌥⌘5 from the AW expects Call there) rely on the focused display; Call's WhatsApp is parked wherever the run last showed it, and e2e seeds no profile, so no preference. c10 ("code where I clicked") only passes because Dev is parked on the AW. Plan: c1 and c8 become `koko switch 5 --display <side>` (a named display is never steered, so later steps keep their state); c10 becomes ⌃⌥⌘B on the clicked display, which still reads the focused display and keeps its catch. c3, c18, c19 and c22 switch Web/Dev from the AW, where those workspaces live; they hold under the new rule.

## Risks

- Other live scenarios press digits for hidden workspaces from a given side (zones-01:272 ⌃⌥⌘4 from the MacBook expects Web there; zones-02:572, presets-01:619, day-02:982). Not in this Issue's criteria; they may assume the old rule. Not run here (live e2e is the owner's).
- Multi-display behaviour is core- and Engine-tested only; not hand-checked.

## Defaults taken

- With one display no pointer move is issued: the pointer is on it already, and single-display tests keep their exact effects.
- Same-display pointer target: the focused window when it is a tracked window shown on that display, else the visible-frame centre (decision 5 "the window that has the keyboard on that display").
- The ADR is ADR-0017.
