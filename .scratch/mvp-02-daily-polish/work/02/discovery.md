# Issue 02 discovery

## Files that change

- `Sources/KokoCore/Events/Effect.swift:7`: new case `activateApp(BundleID)`; the batch order doc names it with the focus.
- `Sources/KokoCore/Workspace/BundleID.swift:2`: `BundleID.finder` (`com.apple.finder`).
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:48`: when `focusShownMember` returns nothing, return `[park, .activateApp(.finder)]`; doc comment at :11.
- `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:37`: `activateApp(_ bundleID:) async throws`.
- `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:82`: finds the running app by bundle id (`NSRunningApplication.runningApplications(withBundleIdentifier:)`) and activates it on that app's worker thread, as the `.activateApp` step does (`AccessibilityElement.swift:99`).
- `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:48`: `activateApp()` on the worker thread.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:151` `enqueue`, `:182` `carryOut`, `:209` extension: the activation has no binding, so it gets a lane of its own (pid -1, which no process has); it has no moved window, so it is coalesced like a focus (at most one focus or activation pending across lanes).
- `GLOSSARY.md:217` "Effect": add the app activation.
- Tests: `Tests/KokoCoreTests/SendTests.swift` (new test), `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift` (`Call.activateApp`, recorded through `carryOut`), `EngineEffectsTests.swift` (new test; the `willCall` switch at :80), `Support/RandomEngineRun.swift:548` `call(for:)`, `Tests/KokoCoreTests/Support/RandomEvents.swift:238` (`apply` switch).

## Plan

1. Discovery; commit.
2. Core: add the case and `BundleID.finder` with the send rule unchanged; SendTests test "sending the active workspace's last shown member parks it and activates Finder"; see it fail; make it pass; fix exhaustive switches; commit.
3. Engine: `WindowSystem.activateApp`, the fake, the dispatcher lane; EngineEffectsTests test that a send of the last shown window reaches the window system as the park, then the Finder activation; see it fail first (dispatcher drops it); commit.
4. Live implementation, glossary; targeted checks; commit.

The "another shown member is left" case is the existing SendTests test `sending moves the front window ... focuses the next most recently focused member`, kept as is.

## Defaults taken

- Finder not running (it relaunches itself; only a `defaults` hack quits it): the activation does nothing.
- Only `sendFrontWindow` changes; a switch to an empty workspace still leaves focus with the app in front (`focusEffect`, `WorkspaceState+Switch.swift:167`), as the Issue scopes it.

## Risks

- Activating Finder while it has a window parked in another workspace may make that window key; the `activated` rule (branch 4) would then switch to that workspace. `smoke.sh setup` puts a Finder window in workspace 2, so `smoke.sh prompts` after install exercises exactly this; not run here (needs the installed app). The Issue states Finder activation gives the desktop; that holds when Finder has no other window.
- The park and the activation run on different lanes, so the activation may land before the park.
