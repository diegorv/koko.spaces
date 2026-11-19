# 04: A koko URL switches workspaces

**What to build:** `koko://switch?number=N`, N in 1...9, sends `Event.switchToNumber(N)` (Sources/KokoCore/Events/Event.swift:21), the event of the ⌃⌥⌘N hotkey, so it behaves exactly like the hotkey, including the announcement when no workspace has that number. The scheme is declared in `Bundle/Info.plist` (`CFBundleURLTypes`). The app delegate's `application(_:open:)` receives it and sends the event only while `Engine.trust` is `.trusted` (Engine.swift:24); otherwise it logs and drops it. Parsing is a pure function in KokoCore.

**Files:** Bundle/Info.plist, Sources/KokoCore/Events/SwitchURL.swift, Sources/KokoSpaces/AppDelegate.swift, Tests/KokoCoreTests/SwitchURLTests.swift

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- **Test first:** a table test (SW-20) of the parser. `koko://switch?number=1` and `…=9` give 1 and 9. These give nil: `…=0`, `…=10`, a missing or non-numeric `number`, another host, another scheme, extra path. Run it and see it fail before the parser exists.
- The delegate only checks trust and sends; it has no test of its own. Delivery through LaunchServices is checked on the machine (SW-24, Issue 05). It was checked with a probe app shaped like koko: the delegate receives the URL once the app is registered from `~/Applications`, and it does not come to the front.
- Any local process can open this URL. It does no more than the hotkey can (ADR-0009).
- `scripts/install.sh` copies the app with `ditto` and then opens it. Whether that registers the scheme is checked in Issue 05; if it does not, that Issue adds the `lsregister -f` call.

**Rules:** SW-20, SW-28, SW-38.

- [ ] The parser test fails first, then passes.
- [ ] `plutil -lint Bundle/Info.plist` passes, as `scripts/bundle.sh` checks.
