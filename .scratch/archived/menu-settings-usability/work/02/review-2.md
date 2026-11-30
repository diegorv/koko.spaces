VERDICT: APPROVED

Re-review, round 2, of the fixes after b292e6aa (commit 194a1dee): `Sources/KokoSpaces/SettingsWindowView.swift` and `docs/spec/menu-bar-and-login.md`.

## Previous findings

| # | Previous finding | Status | Evidence |
|---|---|---|---|
| 1 | minor: the `fixedSize()` workspace picker lets a long workspace name push the row's controls past its edge | resolved | SettingsWindowView.swift:253-257: the picker's `fixedSize()` is now `.frame(maxWidth: 160)` with `.layoutPriority(1)`, so it can no longer grow past 160 pt. The checkbox and button keep `fixedSize()` and the borderless style, and the name keeps `lineLimit(1)` with tail truncation. The view comment at :231-235 and the spec's Apps paragraph now say the picker keeps its size only up to 160 pt. This is SwiftUI with no unit test, so "tested" means the build: the typecheck passes. Nobody has looked at it on screen (see new finding 1). |
| 2 | minor: names will probably truncate at 680 pt | rejection stands | The review asked for no code change. The Issue accepts truncation ("a name that does not fit is truncated, not wrapped"), and `.help(item.name)` shows the full name on hover. Whether it reads well is the owner's by-hand check. |
| 3 | nit: the spec's Evidence does not name the new test | resolved | The Evidence line in docs/spec/menu-bar-and-login.md now lists "each control of an app rule row names its app and what it does" next to the Apps tests. |

## Acceptance criteria re-checked

- [met] `docs/spec/menu-bar-and-login.md` updated. — The Apps paragraph now says "the checkbox and button keep their size, the picker keeps its own up to 160 pt (a longer workspace name is cut short in it), and a name that does not fit is truncated". That matches SettingsWindowView.swift:253-257. The note's text and the VoiceOver labels are unchanged from round 1.
- [met] The typecheck check and the full suite pass. — I ran `relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'`: exit 0. I ran `relay timeout 300 scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`: exit 0, 54 of 54 passed. The fixes touch only a SwiftUI view, which has no unit tests, and docs. The ship driver runs the full suite before delivery.
- [not met] By hand: with the owner's rules (Google Chrome, GitHub Desktop, Herdr, Claude, KokoBrain, Spotify) every row has the same height at the default width. — Owner-only: it needs the built app with the owner's rules. The capped picker still keeps the row to one line in code. Nobody has looked at it on screen.
- [not met] By hand with VoiceOver: each row's three controls are read with the app's name and what they do. — Owner-only: it needs VoiceOver. The fix left `.accessibilityLabel(SettingsWindowModel.workspacePickerLabel(item.name))` on the picker (:258) and did not touch the other two labels.

## Checks run

- `relay check-records` returned "no record of this tree". I cited 0 test files from records and ran 1 (`Tests/KokoCoreTests/SettingsWindowModelTests.swift`, exit 0).
- Typecheck: exit 0. No command reached its bound (no exit 124).
- No test was weakened or deleted: the fix diff changes no test file. No scope creep: only the view's picker modifiers, its comment and the spec paragraph changed.

## Findings

1. minor — Sources/KokoSpaces/SettingsWindowView.swift:256-257 — A flexible frame with only `maxWidth` takes the width it is offered, up to 160 pt, even when its child would be narrower. `.layoutPriority(1)` then gives the picker that width ahead of the name and the `Spacer`. A macOS menu picker also stretches horizontally, which is why the code used `fixedSize()` before. So the picker will likely be 160 pt in every row, even for a short title like "1 · Web". That leaves the app's name less room than it had under `fixedSize()`, so "Google Chrome" and "GitHub Desktop" truncate sooner. The Issue still allows this (truncated, one line). This is only visible on screen, and it is the owner's call. Fix, optional: if the owner's by-hand check finds the names cut too short, size the picker to its ideal width and cap it there (for example, keep `fixedSize()` and shorten long workspace titles in the menu items), or lower the cap. Otherwise no change.
