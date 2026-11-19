# Issue 04 discovery: a koko URL switches workspaces

## Files that change

- `Tests/KokoCoreTests/SwitchURLTests.swift` (new): the SW-20 table test of the parser.
- `Sources/KokoCore/Events/SwitchURL.swift` (new): `package enum SwitchURL` with a pure `static func number(in url: URL) -> Int?`, built on `URLComponents` (Foundation only, SW-14).
- `Sources/KokoSpaces/AppDelegate.swift:6`: add `application(_:open:)`. For each URL: parse; nil → log and drop; `Self.engine?.trust != .trusted` → log and drop; else `engine.send(.switchToNumber(n))` (Event.swift:21, Engine.swift:164). A `Logger` with category `url` (SW-28).
- `Bundle/Info.plist`: `CFBundleURLTypes` with one entry, `CFBundleURLName` `dev.diegorv.koko-spaces`, `CFBundleURLSchemes` `[koko]`.

## Plan

1. Write `SwitchURLTests` with `@Test(arguments:)` rows: `koko://switch?number=1` → 1, `…=9` → 9; nil for `=0`, `=10`, no `number`, `number=` empty, `number=abc`, host `other`, scheme `http`, extra path `koko://switch/extra?number=1`. Run it, see it fail to compile.
2. Add `SwitchURL.number(in:)`: scheme `koko` and host `switch` (both compared lowercased, since URL schemes and hosts are case-insensitive), path empty, the first `number` query item read with `Int(_:)`, kept only in `1...9`.
3. Add the delegate method and the plist entry; `plutil -lint Bundle/Info.plist`.

## Prior art

- Pure parser with a table test, same layout: `Sources/KokoCore/Displays/BarTopInset.swift` and `Tests/KokoCoreTests/BarTopInsetTests.swift` (Issue 01, `.scratch/bar-bridge/work/01/`). Differs only in input type (URL) and result (`Int?`).
- Trust check in the app target: `engine.trust != .trusted` as in `KokoSpacesApp.swift:69` and `DebugMenu.swift:27`.

## Defaults taken

- The parser returns the number, not an `Event`: the Issue's test speaks of "gives 1 and 9"; the delegate wraps it in `.switchToNumber`.
- `koko://switch/?number=1` (path `/`) counts as extra path → nil. The bar sends no slash.
- Other query items are ignored; a repeated `number` uses the first. A `+1` that `Int` accepts gives 1: harmless, same as the hotkey.
- The log line names the reason only; the URL itself is logged with the default (private) privacy, since any process can send it.

## Risks

- A URL that launches koko (koko not running) arrives before the first trust reading, so it is dropped as untrusted. The spec allows this ("only while trusted"). Not checked: whether the bar ever opens the URL while koko is not running.
- The delegate has no test (Issue note); delivery through LaunchServices is Issue 05 (SW-24).
