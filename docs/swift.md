# Swift guidelines

The rules every koko.spaces change follows. Tickets and reviews cite them by number (SW-n). Numbers are stable: a rule that stops applying is marked _retired_, never renumbered or reused. New rules get the next free number.

Written for a developer who knows TypeScript and Rust and is new to Swift. Each rule is one line, followed by why.

The package targets macOS 26 with the Swift 6.4 toolchain, Swift 6 language mode and SwiftPM. [Package manifest](../Package.swift) · [ADR-0006](adr/0006-swiftpm-layout-and-strict-concurrency.md)

## Concurrency

- **SW-1** Swift 6 language mode with `NonisolatedNonsendingByDefault` enabled on every target, and zero warnings.
  _Why:_ data races become compile errors from day one; with this feature a `nonisolated async` function runs on its caller's actor, which is easier to reason about. ([SE-0461](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md))
- **SW-2** The app target uses `defaultIsolation(MainActor.self)`; `KokoCore` and `KokoPlatform` keep the default (nonisolated) and state isolation explicitly.
  _Why:_ UI code is main-thread anyway, while a nonisolated core of `Sendable` values can be tested without `@MainActor`. ([SE-0466](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0466-control-default-actor-isolation.md))
- **SW-3** Never block inside an `async` function (synchronous AX calls, semaphores, `sleep`, file locks).
  _Why:_ the cooperative pool has about one thread per core; one blocked task starves the rest. "async" does not mean "background".
- **SW-4** Run Accessibility calls on one dedicated `Thread` with its own `CFRunLoop` per target app, bridged to `async throws` with `withCheckedThrowingContinuation` and `withTaskCancellationHandler`.
  _Why:_ a hung app then stalls only its own thread, never the UI or other apps (AeroSpace does this); AX observers need a run loop on that thread anyway.
- **SW-5** `AXUIElement` and `AXObserver` never leave their app's thread; only ids and `Sendable` value snapshots cross.
  _Why:_ AX references are not `Sendable`; confining them removes a whole class of races.
- **SW-6** Set `AXUIElementSetMessagingTimeout` (about 1 s) on every app element.
  _Why:_ the system default is several seconds per call, which turns one hung app into a frozen switch.
- **SW-7** Turn C callbacks (AX observers, NSWorkspace notifications) into one ordered stream with `AsyncStream.makeStream(of:)`, consumed by a single `for await` loop.
  _Why:_ a separate unstructured `Task` per callback has no ordering guarantee; the core must see events in order.
- **SW-8** Event taps and Carbon hotkeys are installed on the main run loop, entered with `MainActor.assumeIsolated`, decide synchronously in O(1), and re-enable themselves on `tapDisabledByTimeout`. Hotkeys use Carbon `RegisterEventHotKey` through a small in-repo wrapper that checks the hotkey signature.
  _Why:_ swallowing a key means returning from the callback at once; `NSEvent` global monitors cannot swallow keys (a PoC bug), and zero dependencies is the default.
- **SW-9** Shared mutable state lives in an `actor`; if a synchronous C callback must read it, use `Mutex` or `Atomic` from `Synchronization`. Never `NSLock`, `DispatchQueue` or `OSAtomic`.
  _Why:_ compiler-checked isolation replaces hand-maintained "which queue am I on" comments. ([SE-0433](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0433-mutex.md))
- **SW-10** Every `@unchecked Sendable` or `nonisolated(unsafe)` carries a `// Safety:` comment naming the invariant that makes it safe.
  _Why:_ these are Swift's `unsafe impl Send`; reviewers grep for them.
- **SW-11** Prefer structured concurrency (`async let`, task groups). Every unstructured `Task` is stored and cancelled by its owner; `Task.detached` needs a written reason.
  _Why:_ leaked tasks outlive their owner and keep `self` alive.
- **SW-45** CPU-bound work and short blocking calls that are not AX (reading the CoreGraphics window list, JSON encoding and decoding) are marked `@concurrent`, so they run off the caller's actor. A blocking wait that can last (a socket `poll`, `sleep`, a lock another thread holds) runs on its own `Thread`, bridged with a continuation (SW-3, SW-4).
  _Why:_ with `NonisolatedNonsendingByDefault` (SW-1), a plain `nonisolated async` function runs on its caller's actor, so a scan started from the main actor would run on the main thread. `@concurrent` work still runs on the cooperative pool, where a long wait starves the rest. ([SE-0461](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md))
- **SW-12** Never drop a user intent: the core processes events in order and the executor coalesces moves per window (latest wins). Write such policies as core rules, not as locks.
  _Why:_ the PoC lost the second of two rapid switches because a launcher was "busy".

## Architecture

- **SW-13** Functional core, imperative shell: `WorkspaceState.handle(_:) -> [Effect]` is pure; the Engine carries out effects.
  _Why:_ deterministic, testable without windows (ADR-0002); it is the Redux/Elm shape a TypeScript developer already knows.
- **SW-14** Modules are fences: `KokoCore` imports only Foundation and CoreGraphics value types, enforced by a lint check.
  _Why:_ SwiftPM does not stop `import AppKit` inside a target, so the boundary needs a check to stay real.
- **SW-15** Protocols are the seams (`WindowSystem`, `RuntimeStateFile`, `DisplayProvider`…), each with a live and a fake implementation, shaped around what the core needs rather than around AX.
  _Why:_ this is how the Engine is tested without Accessibility.
- **SW-16** Inject dependencies through initializers and wire them in one composition root. No DI framework, no `static let shared` outside that root.
  _Why:_ globals make tests share state and hide dependencies (the Plonk AppDelegate problem).
- **SW-17** Use SwiftUI for the menu (`MenuBarExtra` with `.menu` style) and for the contents of the setup and Settings windows, build-mode panel and name prompt. AppKit controllers own the windows and panels and host their SwiftUI content. The name prompt uses a non-activating panel that can become key. A panel must be able to get key focus even if macOS declines `NSApp.activate()`. Use AppKit panels for overlays and CoreGraphics for event taps. Drop to `NSStatusItem` only for a concrete need.
  _Why:_ SwiftUI is less code for a learner; AppKit is required where SwiftUI has no equivalent (click-through panels), and SwiftUI's `openWindow` works only from inside a view, which an agent app (`LSUIElement`) without a main window does not have when an event arrives.
- **SW-46** The single-instance check runs before any UI: the `@main` type is an `enum` whose `static func main()` looks for another running copy with the same bundle id, asks it to show itself and exits if there is one, and otherwise calls the SwiftUI app's `main()` (that `App` type then has no `@main`).
  _Why:_ by the time a SwiftUI `App`'s initializer runs, scene setup has started; the check must come before the runtime state or any window is touched.
- **SW-18** Use `@Observable` (Observation framework), not `ObservableObject` or `@Published`.
  _Why:_ per-property tracking and less boilerplate; the older pattern is the macOS 13 idiom.

## Testing

- **SW-19** Swift Testing only (`import Testing`, `@Test`, `#expect`, `#require`, `@Suite struct` with `init` as setup). XCTest only for UI or performance tests.
  _Why:_ current Apple default, used by Plonk and AeroSpace; better failure messages.
- **SW-20** Table-shaped cases use `@Test(arguments:)`; test names are sentences written as raw identifiers, e.g. `` func `parks in the corner away from the neighbour display`() ``.
  _Why:_ one failure per row instead of a loop that stops at the first; names document behaviour.
- **SW-21** Tests share no mutable globals; `.serialized` is a last resort.
  _Why:_ Swift Testing runs tests in parallel by default.
- **SW-22** Use hand-written fakes that keep state in memory and record calls.
  _Why:_ fakes let tests check which moves the engine requested. SW-24 covers what happens when macOS receives those requests.
- **SW-23** Core tests assert `(state, event) -> (new state, effects)` with `Equatable` values inline, and check the invariants after every step.
  _Why:_ tests describe behaviour, not implementation details; snapshot libraries hide intent.
- **SW-47** Randomised tests use a small seeded generator in the test support folder (for example SplitMix64 conforming to `RandomNumberGenerator`) and report the seed when they fail.
  _Why:_ the standard library has no seeded generator, and `SystemRandomNumberGenerator` makes a failing sequence impossible to replay.
- **SW-24** For an Issue that changes what someone sees on the desk, name the live E2E profiles and scenario IDs that cover it on its `E2E:` acceptance line, and omit the line when no runnable scenario covers it. For behavior that needs a person, such as unplugging a display or responding to a permission dialog, link the relevant [manual check](manual-checks.md).
  _Why:_ the live suite exercises real windows and hotkeys. After merge, the Issue stays `ready-for-human` until the owner completes every required desk check (the E2E run passes and its report is recorded, and each linked manual check is recorded). [Issue sign-off rules](agents/issue-tracker.md#e2e-sign-off-for-issues-that-touch-the-desk)

## Style and hygiene

- **SW-25** Follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/): clarity at the point of use, `UpperCamelCase` types, `lowerCamelCase` members, `isX` for Bools, argument labels that read as phrases.
  _Why:_ the language's own conventions; copied code is renamed to match.
- **SW-26** Access control: `internal` by default, `private` wherever possible, `package` for cross-module APIs, never `public`. Classes are `final` unless designed for subclassing.
  _Why:_ it is an app, not a library; small surfaces are easier to change.
- **SW-27** Errors: untyped `throws` with a per-area `enum …Error: Error`; typed throws only inside a module for a closed set the caller switches over. No `try!`; `precondition` only for programmer errors.
  _Why:_ typed throws spread rigidly across APIs ([SE-0413](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0413-typed-throws.md)); crashing a window manager strands windows.
- **SW-28** Log through `EventLog`, which writes `Logger(subsystem: "dev.diegorv.koko-spaces", category:)`, one category per area, and koko's own day files; each class gets its `EventLog` by injection, from the composition root or the Engine's `eventLog`. A line's public part holds only non-sensitive ids, counts, codes and type names, with two exceptions: the bundle id in an `effect not carried out` line, and the screen name in `announce on <screen>`. A path, a URL, an error's description, a title or a workspace, profile or slot name goes in its private part, private in the unified log and kept in the 0600 day files under the record's `private` key, printed only by `koko log --private`. No `print` or `NSLog`.
  _Why:_ window titles are private by default; read logs live with `log stream --level debug --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'` (the `process` term leaves out the lines koko's tests write under the same subsystem), and after the fact with `koko log`.
- **SW-48** A log line never tests a core rule again. What changed is a fact: a pure line builder reads it from the states before and after. Why the core did or refused something, or which branch of a rule ran where the states do not show it, is a decision, and it comes from the core: from a pure `package` query that the rule's own guard reads, asked of the state the rule asked it of, when it depends only on the state before the event and the event (`Eligibility.decision`, `switchTarget(of:)`); or from a value the rule hands out through `handle`'s inout overload, when it exists only while the rule runs. Never from a field of `WorkspaceState`, and never from a line builder that tests a guard again, copies a core helper or runs the reducer a second time. A reason enum with no payload carries its log word as its raw value; the builder formats an outcome that has a payload. A third out-value of `handle` folds the out-values into one struct. A label a builder already infers from the two states (the place-end reasons, the shown lines' ` via …`) stays as it is until its rule changes.
  _Why:_ a copy of a rule keeps giving the old reason after the rule changes, and the log is read after a bug, when no one can check it. A KokoCore test ties each such query or value to what the rule does.
- **SW-29** `///` doc comments on every non-private type and on every function whose contract is not obvious.
  _Why:_ the codebase is also the learning material; Xcode shows these on hover.
- **SW-30** One primary type per file, named after it; folders by feature (`Workspace/`, `Zones/`, `Parking/`), not by kind; one extension per protocol conformance.
  _Why:_ agents and humans find code by name; feature folders keep related code together.
- **SW-31** Format and lint with the toolchain's `swift format` (config checked in, `lint --strict` in the typecheck check). No extra linter until a recurring problem justifies one.
  _Why:_ zero install in every worktree; one Apple-maintained tool.

## Persistence

- **SW-32** Persist with `Codable` structs and `JSONEncoder` using `[.prettyPrinted, .sortedKeys]`, under `~/Library/Application Support/dev.diegorv.koko-spaces/`.
  _Why:_ diffable, human-readable files.
- **SW-33** Write files atomically (`Data.write(to:options: .atomic)`).
  _Why:_ a crash during a write never leaves half a file.
- **SW-34** During normal operation, the engine waits for the `state.json` write attempt before dispatching moves from an event that changes anything `state.json` holds other than window titles. The first title-only change schedules a write for three seconds later. On quit, the engine dispatches the restores and waits for them before attempting the final write. User settings live in `settings.json`.
  _Why:_ writing first lets recovery find a parked window's last on-screen frame. If a write fails, the engine logs the error and still dispatches the moves. Recovery then has only the last successful write. [ADR-0005](adr/0005-runtime-state-written-before-effects.md) · [Persistence and recovery](spec/persistence-and-recovery.md#when-the-runtime-state-is-written)
- **SW-35** Give `state.json` and `settings.json` a top-level `schemaVersion`. Decode the version first, migrate step by step in pure tested functions, give new fields defaults with `decodeIfPresent`, and set an undecodable file aside with a `.bad` suffix. The bar export, `snapshot.json`, uses `protocolVersion`.
  _Why:_ later MVPs add fields without losing the user's workspaces.

## Pitfalls for TypeScript and Rust developers

- **SW-36** `struct` and `enum` are values (collections are copy-on-write); `class` is a shared reference whose properties can change even through a `let`. Default to `struct`.
  _Why:_ unlike Rust, `let` on a class instance does not freeze it.
- **SW-37** ARC, not GC or a borrow checker: a closure stored on `self` that captures `self` is a cycle. Use `[weak self]`, `weak var delegate`, and cancel long-running `for await` loops on teardown. `Unmanaged.passUnretained(self)` in C callbacks requires the owner to outlive the registration.
  _Why:_ leaks and use-after-free in callbacks are the classic Swift/C bugs.
- **SW-38** Unwrap optionals with `guard let`, `if let` or `??`; avoid `!` and `T!`. Optional chaining silently yields nil, so check that a no-op is really intended.
  _Why:_ a force-unwrap crash strands parked windows until relaunch.
- **SW-39** `some P` is Rust's `impl Trait`; `any P` is `dyn Trait`. Prefer `some` and generics; use `any` for heterogeneous storage and injected dependencies.
  _Why:_ static dispatch by default, boxing only where needed.
- **SW-40** Enums with associated values are Rust enums or TS discriminated unions: switch over them exhaustively without `default:` so a new case breaks the build. Integer overflow traps in release builds too. `String` is not Int-indexable. `===` is identity, `==` is equality.
  _Why:_ the compiler then lists every place a new event or effect must be handled.

## koko-specific

- **SW-41** The core uses one coordinate space: global, origin at the main display's top-left, y growing downward (the AX/CoreGraphics space). Convert from AppKit's bottom-left space only at the platform boundary, with the main display height as a parameter.
  _Why:_ mixed coordinate spaces are the most common window-manager bug; a parameterised flip is testable.
- **SW-42** A test file lives at `Tests/<Target>/<Suite>.swift` and declares exactly one top-level type named `<Suite>` ending in `Tests`; shared helpers go in a `Support` folder.
  _Why:_ the one-file test runner derives its filter from the file name, and Swift Testing treats a filter that matches nothing as a pass.
- **SW-43** `KokoCore` is deterministic: no `Date()`, `UUID()`, randomness or environment reads. Ids come from counters in the state; time and randomness, if ever needed, are passed in.
  _Why:_ the same events must always produce the same state and effects, or tests and crash recovery stop being trustworthy.
- **SW-44** Code copied from another project keeps a one-line comment naming its source at the top of the file, is renamed into koko vocabulary, and its licence is listed in the [third-party notices](../THIRD_PARTY_NOTICES.md).
  _Why:_ MIT requires the notice; the source comment tells the next reader where to look for history (ADR-0008).
