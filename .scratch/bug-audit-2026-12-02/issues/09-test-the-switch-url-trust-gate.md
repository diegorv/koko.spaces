# 09: The switch URL's trust check is tested

**What to build:** The check that drops a `koko://switch` URL while koko is not trusted moves into `KokoPlatform`, where a test can reach it, and gets tests.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (tests area; a second reading confirmed it)

## Problem and evidence

`Sources/KokoSpaces/AppDelegate.swift:37` holds the only guard (`guard let engine = Self.engine, engine.trust == .trusted else { ... continue }`) before `engine.send(event)` (`:43`). `Engine.send` enqueues without a trust check (`Sources/KokoPlatform/Engine/Engine.swift:260-267`). `KokoSpaces` has no test target (`Package.swift`), `EngineTrustTests` has no URL case, and `docs/spec/bar-bridge.md:115-121` tags it `safety` `untested`.

The sketchybar-v2 bar on the owner's Mac clicks this URL for every pill. If a refactor loses the guard, a click while Accessibility is revoked switches the desk and parks or restores windows while koko is untrusted, and no test fails.

## Acceptance criteria

- [ ] The gate lives in `KokoPlatform` (for example `Engine.openSwitchURL(_:)`), and `AppDelegate` only forwards the URL.
- [ ] With a fake trust source: untrusted, revoked, and trusted-but-not-launched each send no event.
- [ ] Trusted and launched sends exactly one `switchToNumber` (and the `display=` form its one event).
- [ ] `bar-bridge.md` drops the `untested` tag.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. Behaviour today is correct; this guards it.
