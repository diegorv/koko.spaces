# 02: The Engine answers a request after the state is written, with a revision

**What to build:** This Issue adds a request/reply path and a revision to the Engine. It adds no socket, no command and no Event. It can run in parallel with Issue 01, because the two share no code.

Today `Engine.send(_:)` is fire-and-forget, and nothing tells a caller whether an event changed anything. The CLI (Issues 03 and 04) needs three things: an answer that comes after the state write (ADR-0005), a token that says whether the desk moved, and a check of that token at the moment the request is handled.

The envelope and `perform`:
- The element of the Engine's stream becomes an envelope. It holds either an `Event` (from `send`) or a request with its reply continuation. `send(_:)` keeps its signature and its behaviour.
- `perform(_:) async` enqueues a mutation behind everything sent before it and returns its reply.
- A read is enqueued the same way. It is a main-actor closure from the state and the revision to a value, run between events, so a read never pairs a new state with an old revision while a write is pending.
- A mutation carries an optional if-revision, a dry-run flag and a main-actor `resolve` closure, `(WorkspaceState) -> Result<EngineResolution<Payload>, EngineRefusal>`.
- The resolution is the one place where a caller's data reaches the reply. It holds the events, command-layer `messages` (put before the announce texts in the reply), a caller `payload`, and an optional main-actor `refine` closure `(payload, before, after) -> payload` that the loop runs once the events are handled, on the real state or on the dry-run copy. The reply carries the payload back. Issue 04's `CommandResolution` (display, `focusOnly`) is the payload, and Issue 07 sets `refine` to fill in the new workspace. Neither Issue changes these types.

The loop answers a mutation between events, in this order:
1. `trust` must be `.trusted`, else `notTrusted`. `state.isLaunched` must be true, else `notReady`.
2. The if-revision, when given, must equal the current revision token, else `revisionConflict(current:)`.
3. `resolve` runs against the current state. A refusal is returned as is.
4. A dry run handles the events on a copy (`var copy = state`, SW-13). It replies whether the revision key of the copy differs from the current one, with the copy's `announce` texts as `messages`.
5. A real run sends each event through the same step as `process(_:)`, one after the other, in the same loop turn.
6. The revision is bumped when the key changed (see below).
7. The reply is sent once the last event's step has returned, so after its `persist` (ADR-0005). It carries the revision, `changed` (the counter moved), `messages` (the resolution's messages, then the `announce` texts of every event) and the payload, refined from the state before and after when `refine` is set. A dry run refines from the state and the copy the same way.

A refused request and a dry run never touch the real state, never write and never dispatch. The real run does not wait for effects: a hung app holds up no reply. A yield that is not `.enqueued` (after `finish()`) is answered `shuttingDown` at once, so `perform` never hangs. A read after `finish()` gets no value.

The revision:
- The Engine keeps a counter and the last revision key. It exposes the token `"<pid>:<counter>"`, built from the Engine's `pid`.
- At the end of every step of `process(_:)`, the Engine builds the key and bumps the counter by one when the key differs from the last one. A step includes the landed parks folded in at its start. So events from `send`, events processed directly (as tests do), and a mutation's events all count. A read or a refused request changes nothing.
- The key is the read model built with every title set to nil and app names nil. Issue 03 adds live fields to the read model (revision, pid, trust, focused display, `source`). They must stay out of the key, so a title change or a click never moves the revision. Any change to membership, placement, zones, names or the shown workspaces does. Issue 03 also adds `showingAll`, each workspace's `variants` (with `active`) and `windows[].leftAlone`, which are not live fields and enter the key with no change here.
- The revision lives in memory only. It is never written to `state.json`, and it restarts on every launch.

`state.json`, `settings.json`, `snapshot.json` and the bar's notification do not change.

**Files:** Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/EngineRequest.swift, Sources/KokoPlatform/Engine/Engine+Revision.swift, Sources/KokoCore/ReadModel/ReadModel.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/FakeRuntimeStateFile.swift, Tests/KokoPlatformTests/Support/CallLog.swift, Tests/KokoCoreTests/ReadModelTests.swift, GLOSSARY.md

**File notes:** New files: `EngineRequest.swift` (the envelope, the mutation, the refusal and the reply), `Engine+Revision.swift`, `EngineRequestTests.swift`.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Revision, Reply) and Implementation Decisions (Engine request path). The relay agent reads only this Issue and the docs in `.agent-relay-lite/config.json`, so everything it needs is restated here.
- This Issue folds in the Engine part of the archived cli-control Prerequisites batch (`.scratch/archive/cli-control/spec.md:41-48`: `perform`, the revision counter, a read-model projection). D3 is met (roadmap decision 10). The line numbers in that spec and in audit A are stale, so use the ones below.
- Line numbers are from main at e4cd69e. Find the code by the names given if it moved.

What the Engine does today (`Sources/KokoPlatform/Engine/Engine.swift`):
- The stream is `AsyncStream<Event>` and its continuation (`:136-138`), made in `init` (`:179`).
- `send` yields and counts `.enqueued` yields in `queuedEventCount` (`:200-203`, the counter at `:126-128`). After `finish()` (`:206-208`) a yield is dropped without a word.
- `run` is `for await event in events { await process(event); queuedEventCount -= 1 }`, then `waitForEffects()` (`:226-232`).
- `process` (`:257-303`) keeps `unwritten = state` (`:258`), folds in landed parks with `state.handle` (`:259`, from `EffectDispatcher.takeLandedParks()`, `EffectDispatcher.swift:142`), handles the event (`:266`), clears the Engine's prompt flags, writes variants, calls `didHandle` (`:284`), and has a `.quit` branch (`:285-291`). It then awaits `persist` (`:292`) and dispatches (`:293-302`) without waiting for the effects.
- `persist` (`Engine+RuntimeState.swift:39-63`) awaits the write only for a `.other` change. A title-only change is debounced by 3 s (`:44-48`), and `.none` writes no state file. The reply is therefore "after the step's `persist` returned", and a title-only change does not wait for its debounce, just as a hotkey does not.
- `didHandle` (`:129-132`) is a single-slot test seam called before the write. `EngineVariantsTests.swift:54` and `RandomEngineRun.swift` use it.
- `pid` (`:66-67`) defaults to 0 in tests, so their token reads `"0:<n>"`. Pass a `pid` to check the format.
- `trust` (`:27`) starts `.untrusted`. `Engine+Trust.swift:14-32` sets `.trusted` and `.revoked`. `isLaunched` is `!workspaces.isEmpty` (`Sources/KokoCore/Workspace/WorkspaceState.swift:106`). Before it holds, the reducer ignores everything but `launched` and `setAccordionPadding` and returns `[]` (`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:17-23`).
- Refusals in the reducer are a silent `[]` or an `.announce(String)` (`Sources/KokoCore/Events/Effect.swift:22`). This Issue passes the announce texts through as `messages`. Precise refusals come from Issue 04's resolver.

How to change it:
- Keep `process(_ event:)`, `didHandle` and `queuedEventCount` as they are. The ADR-0005 order tests, `EngineVariantsTests` and `RandomEngineRun` depend on their timing. One way: move the body of `process` into a private step that returns the event's effects. `process` calls it and drops the result, and the request path calls it to collect the `announce` texts. The step's order (fold, handle, prompt flags, `didHandle`, `persist`, dispatch) does not change. The revision bump goes at the end of the step, in both branches.
- `queuedEventCount` counts envelopes as it counts events today: `+1` on an `.enqueued` yield of any envelope, `-1` after the loop handles it.
- A suggested shape, in `EngineRequest.swift` (other names are fine as long as the same data is carried):
  - `package struct EngineResolution<Payload: Sendable>: Sendable { events: [Event]; messages: [String] = []; payload: Payload; refine: (@MainActor @Sendable (Payload, _ before: WorkspaceState, _ after: WorkspaceState) -> Payload)? = nil }`.
  - `package struct EngineMutation<Payload: Sendable>: Sendable { ifRevision: String?; isDryRun: Bool; resolve: @MainActor @Sendable (WorkspaceState) -> Result<EngineResolution<Payload>, EngineRefusal> }`.
  - `package enum EngineRefusal: Error, Equatable, Sendable { case notTrusted, notReady, revisionConflict(current: String), shuttingDown, refused(code: String, message: String, choices: [String]) }`. The last case is what a resolver returns. Issue 04 maps its `CommandError` onto it.
  - `package struct EngineReply<Payload: Sendable>: Sendable { revision: String; result: Result<EngineOutcome<Payload>, EngineRefusal> }`, with `EngineOutcome<Payload> { changed: Bool; messages: [String]; payload: Payload }`, both `Equatable` when `Payload` is. A refusal also carries the current revision, because the spec's error reply has one.
  - `perform<Payload: Sendable>(_ mutation: EngineMutation<Payload>) async -> EngineReply<Payload>`. The envelope erases `Payload` the same way it erases a read's `Value`.
  - `read<Value: Sendable>(_ body: @escaping @MainActor @Sendable (WorkspaceState, String) -> Value) async -> Value?`. It returns nil only when the stream has finished. The envelope holds a type-erased closure that runs `body` and resumes the typed continuation.
  - The envelope is a private `Sendable` enum. Every closure in it is `@MainActor @Sendable`, and the continuations are `CheckedContinuation` (SW-10: no `@unchecked Sendable`).
- `perform` handles only user-intent events. Its doc comment says that it must never be given `observed`, `parkLanded`, `launched` or `quit`. The dry-run copy skips the landed-park fold and the `windowsBeingMoved` stamp, which only those events need. The `.quit` branch writes after its effects, and the socket never sends `.quit`. The doc comment is enough: add no runtime check.
- `changed` in a real run means the counter after the request differs from the counter before it. A dry run compares the copy's key with the last key, and the counter does not move.
- `ReadModel` is already `Equatable` (`Sources/KokoCore/ReadModel/ReadModel.swift:8`). Add a pure way to build the key: `static func revisionKey(of state: WorkspaceState) -> ReadModel`. `ReadModel.Window.title` is a `let` and the init reads `window.fingerprint.title` (`:181`), so strip the titles on a copy of the state before building the model, as `withoutTitles` does (`Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:35-41`): `var s = state; for k in s.windows.keys { s.windows[k]?.fingerprint.title = nil }`, then `ReadModel(state: s, appName: { _ in nil })` (`init(state:appName:)`, `:156-194`). Never look up app names for the key. Lookups on the main actor would slow the loop, which is why `BarSnapshot` is built inside its task (`Engine+RuntimeState.swift:94-120`). Building the key is pure, and its cost is about one read model per step.
- The initial last key is the key of the Engine's initial empty state, and the counter starts at 0. The first `launched` therefore moves it to 1.
- Do not touch `BarSnapshot`, `lastSnapshot` or the snapshot write. The bar's compare-before-post stays separate, and its output stays byte-identical.
- The resolver for each command arrives in Issue 04. Here, test with plain closures, for example `{ _ in .success(EngineResolution(events: [.switchToNumber(2, display: nil)], payload: 7)) }`. Use an `Int` or a small `Equatable` struct as the test payload: `()` is not `Equatable`.
- `FakeRuntimeStateFile` has no hold today (`Tests/KokoPlatformTests/Support/FakeRuntimeStateFile.swift:30-35`). Add `holdsWrites` and `release()`, copied from `FakeBarSnapshotFile.swift:14-16,30,36-42`. `CallLog` (`Tests/KokoPlatformTests/Support/CallLog.swift:5-10`) gains the cases the order test needs, for example `.replied`. `FakeWindowSystem.willCall` (`FakeWindowSystem.swift:49-50`) can record window calls into it. `hungPIDs` (`:19-21`) makes an app's calls hang.
- Test setups to copy:
  - the trusted, launched Engine on one display in `EngineEffectsTests.swift:37-47`;
  - title-only observations in `EngineRuntimeStateTests.swift:19-30,294-318`;
  - the arrangement A click on the bare desktop in `EngineBarSnapshotTests.swift:219-248`;
  - for not ready, a trusted Engine whose launch scan is held with `FakeWindowSystem.holdsObservations` and `releaseObservation(_:)` (`FakeWindowSystem.swift:68-90`);
  - for revoked, `FakeTrustSource.report(false)` after the grant (`FakeTrustSource.swift:20-22`).
- Two test names differ from the plan, and both changes are deliberate:
  - "before the first effect is carried out" became "does not wait for the effects". `dispatch` returns at once and the lanes run in their own tasks, so the order of the reply and the first window call is a race. The contract is "after the write, effects not awaited".
  - "a landed park that changes the desk moves the revision" became a guard. `parkLanded` only sets `TrackedWindow.parkedTopLeft` (`WorkspaceState+Handle.swift:58-72`), which no read-model field shows, so today a landed park can never move the revision. The test checks that the fold sits inside the step and adds no bump.
- Glossary entry, in GLOSSARY.md next to Read model (`:263-265`), using the domain-modeling skill's format:
  - **Revision**: an opaque token, `<pid>:<n>`, that counts changes of the read model the CLI sees, leaving out titles, app names and the focused display. It is per app run and is never written to disk.
  - _Avoid_: version, generation, rev number.

- [x] Test first (SW-20), in `Tests/KokoPlatformTests/EngineRequestTests.swift` (one `@MainActor struct EngineRequestTests`, SW-42), each failing before the change:
  - `EngineRequestTests."perform answers after state.json is written and does not wait for the effects"`: the `FakeRuntimeStateFile` write is held. No reply arrives until `release()`. `CallLog` shows `.stateWritten` before `.replied`. With the app in `hungPIDs`, the reply still arrives while its restore hangs.
  - `EngineRequestTests."a switch that changes the desk moves the revision by one and says changed"`: `"<pid>:<n>"` becomes `"<pid>:<n+1>"`, `changed` is true, and `engine.state` equals the pure reducer's result.
  - `EngineRequestTests."an event that changes nothing keeps the revision and says not changed"`: `switchToPrevious` with no previous.
  - `EngineRequestTests."a title-only change keeps the revision"`.
  - `EngineRequestTests."a click that moves only the focused display keeps the revision"`: arrangement A.
  - `EngineRequestTests."events sent with send move the revision, so a later perform sees it"`.
  - `EngineRequestTests."a landed park keeps the revision, because the key shows no park point"`.
  - `EngineRequestTests."a stale if-revision is refused with the current revision and the events are not handled"`: `didHandle` never sees them, and nothing is written or dispatched.
  - `EngineRequestTests."if-revision is checked when the request is handled, after the events queued before it"`: read the token, `send` a switch, then `perform` with that token. The answer is `revisionConflict` naming the newer token.
  - `EngineRequestTests."a dry run says would-change, writes nothing, dispatches nothing and keeps the revision"`: `writeCount` unchanged, `FakeWindowSystem.calls` unchanged, `engine.state` unchanged, and the `announce` texts are passed through (for example "No workspace 7").
  - `EngineRequestTests."before launched a mutation is refused not ready, and while untrusted or revoked not trusted"`: `@Test(arguments:)`.
  - `EngineRequestTests."a read is answered between events with the state and its revision"`: a read queued between two `send`s sees the state and the token after the first and before the second.
  - `EngineRequestTests."perform after finish answers shutting down at once"`: also a read after `finish()` returns nil.
  - `EngineRequestTests."the payload and messages set by resolve come back in the reply, for a real run and a dry run"`: a resolution with a payload and one message gives that payload, and that message ahead of the announce texts, in both replies.
  - `EngineRequestTests."refine sees the state before and after the events, for a real run and a dry run"`: with `[.newWorkspace]` as the events, a `refine` that returns the workspace count after minus before gives 1 for a dry run and 1 for the real run that follows it, and the dry run leaves `engine.state` unchanged.
  - `ReadModelTests."the revision key ignores titles and app names"`: two states that differ only in a title give equal keys, and keys built with different `appName` closures are equal. A changed workspace name gives a different key.
- [x] Guard (passes before and after): `EngineTests`, `EngineRuntimeStateTests`, `EngineEffectsTests`, `EngineBarSnapshotTests`, `EngineVariantsTests` and `EngineRandomSequenceTests` pass unchanged. The bar snapshot output is byte-identical, and the existing `ReadModelTests` exact-JSON cases are unchanged (schema 5).
- [x] `GLOSSARY.md` has the Revision entry.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-23, branch `issue/02-the-engine-answers-a-request-after-the-state-is-written-with-a-revision`: delivered. The Engine answers a request after the state is written, with a revision (`EngineRequestTests`); GLOSSARY has the Revision entry. Fix round: the doc comments of `queuedEventCount` and `finish()` now say "events and requests"; the landed-park note was left for Issue 04. Tests: `swift test` at 62ab756 ran 941 tests in 77 suites, 0 failed. Reviews: round 1 APPROVED (review.md), round 2 APPROVED (review-2.md).
