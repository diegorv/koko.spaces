VERDICT: APPROVED

## Acceptance criteria

- [met] The parser test fails first, then passes. — Commit 1ac4946 adds only `Tests/KokoCoreTests/SwitchURLTests.swift`; the parser arrives in the next commit, f804335. I checked out 1ac4946 in a throwaway detached worktree and ran `scripts/test-file.sh Tests/KokoCoreTests/SwitchURLTests.swift`. It exited 1 with `SwitchURLTests.swift:26:17: error: cannot find 'SwitchURL' in scope`. On the branch head (593ae87) the same command exits 0: 1 test with 14 cases passed. The table covers what the Issue asks for: 1 → 1 and 9 → 9, and nil for 0, 10, a missing `number`, an empty `number`, a non-numeric `number`, another host, another scheme and an extra path. It also adds -1, `KOKO://Switch`, `?other=1` and a lone `/` path.
- [met] `plutil -lint Bundle/Info.plist` passes, as `scripts/bundle.sh` checks. — `plutil -lint Bundle/Info.plist` printed `Bundle/Info.plist: OK` and exited 0. `CFBundleURLTypes` has one entry, with `CFBundleURLName` `dev.diegorv.koko-spaces` (the bundle id) and `CFBundleURLSchemes` `[koko]`. `scripts/bundle.sh:15,19` copies this file into the app and lints the copy.

## Other checks

- Typecheck: `swift build --build-tests` exited 0 with no warnings. `scripts/lint.sh` exited 0.
- My test verdict rests on `Tests/KokoCoreTests/SwitchURLTests.swift`, run with `scripts/test-file.sh`, and on nothing else. `Sources/KokoSpaces/AppDelegate.swift` has no test target (the Issue says the delegate has no test of its own). No test under `Tests/` or `scripts/` names `Info.plist`, `CFBundle`, `AppDelegate` or `koko://`, apart from the new test. I did not run the full suite: that is deliver's job.
- Spec and rules:
  - SW-14: `SwitchURL` imports only Foundation.
  - SW-20: the test is a `@Test(arguments:)` table with a raw-identifier sentence name.
  - SW-28: the logger uses subsystem `dev.diegorv.koko-spaces` and category `url`. The URL is interpolated with the default (private) privacy.
  - SW-38: the code uses `guard let`, with no `!`.
  - The trust check sits in the delegate and `switchToNumber` is unchanged, as the spec's Implementation Decisions require.
  - The URL path is `engine.send(.switchToNumber(n))`, the same call `HotkeyService.register` makes (HotkeyService.swift:91). The main hotkeys stay registered whenever koko is trusted, including in build mode and while the name prompt is open, so the URL and the hotkey behave alike. That includes the no-workspace announcement (`WorkspaceState+Send.swift:4`).
  - The app's only scene is `MenuBarExtra` (KokoSpacesApp.swift:96), so SwiftUI has no `WindowGroup` that could open a window for the URL.
- Scope: the diff touches exactly the four files the Issue lists, plus `work/04/discovery.md`. There is no scope creep.
- The worktree was clean after review. The throwaway probe worktree was removed.

## Findings

1. nit — `Sources/KokoSpaces/AppDelegate.swift:28` and `:32`: both drop lines log at `.info`. By default the unified log keeps `.info` only in memory, so `log show` will not list a dropped URL during Issue 05's check on the machine, unless that check uses `log stream --level info` or `log config`. `EffectDispatcher.swift:65` logs a comparable "dropped" case at `.notice`. Fix: use `logger.notice(...)` for both, or have Issue 05's checklist name `--level info`. This does not block.
2. nit — `Sources/KokoSpaces/AppDelegate.swift:31`: a URL that launches koko (koko was not running) arrives before the first trust reading, so it is dropped as untrusted. The click launches koko and does not switch. The spec allows this ("only while trusted"), and discovery.md lists it under Risks. Fix: no code change. Issue 05 should note what a pill click does while koko is not running. The bar's pid check normally treats koko as offline in that case.
3. nit — `Sources/KokoCore/Events/SwitchURL.swift:11-17`: the parser ignores a user, a password, a port and a fragment, so `koko://u@switch:1?number=2#x` gives 2. `Int(_:)` also accepts `+1`, which discovery.md documents. This is harmless: any local process may open the URL anyway (ADR-0009), and the result is still limited to 1...9. Fix: none needed. If strictness is wanted, add `components.user == nil, components.port == nil` and a table row.

## Resolution

1. Fixed: both drop lines in `Sources/KokoSpaces/AppDelegate.swift` log with `logger.notice`, as `EffectDispatcher.swift` does for its dropped case, so `log show` lists them.
2. Fixed with no code change, as the finding asks: Issue 05's Notes say what a pill click does while koko is not running, and name the `log show` predicate for dropped URLs.
3. Rejected: the finding itself says no fix is needed. Any local process may open the URL (ADR-0009), and the number stays within 1...9, so rejecting a user or port buys nothing.
