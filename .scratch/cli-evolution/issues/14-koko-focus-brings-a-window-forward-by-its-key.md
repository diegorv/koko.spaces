# 14: koko focus brings a window forward by its key

**What to build:** This Issue adds one command:

```
koko focus <window-key> [--json] [--dry-run] [--if-rev <revision>]
```

It raises the window with that key and activates its app, so that the window an agent arranged is the one the owner sees. `send --window` and `zone --window` (Issue 09) move no focus, so a window placed by key can stay behind another one. This command closes that gap. It moves the keyboard to the window and away from the agent's terminal. That is its purpose, and the skill tells agents to run it last. It uses Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. `state.json` and `settings.json` keep their shape.

The window key is `windows[].key` in `koko state` (Issue 03), the window key's raw value, as for `--window` (Issue 09).

One new core event:

- `focusWindow(WindowKey)` returns `[.focus(window: key, binding: window.binding)]` when the key is a tracked window that is not left alone and is shown (`.shown` visibility). Otherwise it returns `[]`. In every case it changes no state. `focusHistory`, `focusedWindow`, `focusedDisplay` and every workspace's `lastFocused` stay as they are. When macOS reports the focus, it sends `activated` for a shown window. That event takes branch 1 of the `activated` rule and does the bookkeeping, exactly as after a click on that window. No switch, no restore and no park follow.

The resolver checks, in this order:
1. No busy check (spec, Busy states). The Engine's trust, ready and if-rev checks run before the resolver (Issue 02). During a drag, with a prompt open, or with a desk re-assert pending, the event goes to the reducer, as ⌃⌥⌘C's focus does. The reducer has no drag or prompt guard on a focus.
2. The key must be a tracked window, else `no_such_window`, with every tracked window key as a choice (decimal strings, ascending). Use Issue 09's lookup, message and choices unchanged.
3. The window must not be left alone (minimized, app hidden or native fullscreen), else `refused` with "window <key> is left alone". This is the same text as Issue 09.
4. The window must be shown (`.shown` visibility), else `refused` with "window <key> is not shown; switch to its workspace first". This is the same text as `zone --window` (Issue 09). Invariants 4 and 5 make this the same test as "no display shows its workspace and show all is off", so during show all a window of a hidden workspace can be focused. The resolver tests visibility, which is what the core rule tests, so a request that passes the resolver never becomes a silent no-op in the core (see Notes for the one case where the two tests differ).
5. Otherwise the resolver returns `[.focusWindow(key)]` and a `CommandResolution` with `display` set to the window's `display`, `focusOnly: true` and `workspace` nil.

The key is printed as its decimal raw value in both refusal texts, for example "window 12 is left alone".

The reply:
- `ok: true`, `focusOnly: true`, `display` set to the key of the window's display (`TrackedWindow.display`), `messages: []` and `workspace: null`.
- `changed: false`. The event changes no state, and the focus is not in the revision key (spec, Revision), so `revision` is the one the request saw. An agent that chains `--if-rev` from each reply can pass this revision on unchanged.
- The same reply comes for a window that already has the keyboard. The focus effect is still sent: a raise is harmless, and koko cannot know that a window it last saw focused is still in front.
- `--dry-run` handles the event on a copy, dispatches nothing and replies exactly as the real run would: `changed: false`, `focusOnly: true`, the same `display`. A dry run checks only the refusals.
- `--if-rev` is checked as on every mutation (Issue 02). A stale revision gets `revision_conflict` (exit 5), and nothing is focused.

Exit codes follow the spec's table: 0 on success, 3 for `no_such_window`, 4 for `refused`, 5 for `revision_conflict`, and 2 for a usage error.

Parser: `focus` takes exactly one positional window key, a whole number of 1 or more, parsed by the same helper as Issue 09's `--window`. The flags `--json`, `--dry-run` and `--if-rev <revision>` are accepted in any order around the key, as for `switch` (Issue 04). Each of these is a usage error (exit 2) decided before any connection:
- a missing key;
- a key that is not a whole number of 1 or more (`abc`, `0`, `-3`, `1.5`);
- a second positional argument;
- `--display` (the window's own display is used);
- `--window` (the key is positional);
- any other unknown flag;
- `--if-rev` with no value.

`koko focus --help` prints the command's help and never connects.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/, Tests/KokoCoreTests/FocusWindowTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/switching-and-show-all.md, docs/spec/README.md, skills/koko/SKILL.md, .scratch/cli-evolution/spec.md

**File notes:** `CommandParser`, `CommandRequest` and `CommandResolver` are from Issues 01, 04 and 09; find them by type name if they moved. `KokoCommand.swift`: the help text. `Sources/KokoPlatform/`: wherever Issues 02-04 put the request handling. New file: `FocusWindowTests.swift`. Also the suite that holds Issue 04's exact-JSON test of the `switch` request. `docs/spec/README.md`: the `cli.md` row's counts. `.scratch/cli-evolution/spec.md`: Release gate item 8 only.

**Blocked by:** 09, 10

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read these sections:
  - Contract: Commands, Window key, Reply (the `focusOnly` bullet names this Issue), Error codes and exit codes, Busy states, Revision.
  - Implementation Decisions: Displays (the `focusWindow(WindowKey)` bullet), Focus ("`koko focus` moves it on purpose"), Verify gap.
  - Owner answers, second round.
- The contract and its reasons are in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N4. The owner's yes is answer 6 in `.scratch/cli-evolution/work/owner-answers-2026-11-23-cli-additions.md`.
- Line numbers are from main at a31ae1a, before Issues 01-13. Those Issues add the command code: `CommandParser`, `CommandRequest`, `CommandReply`, `CommandResolver`, `CommandResolution` (with Issue 08's `wroteSettings` flag, false here), `CommandErrorCode`, `Engine.perform`, `EngineResolution`, and Issue 04's `RandomEngineRun` CLI input. Issue 09 adds the window-key parsing, the `no_such_window` lookup and the left-alone refusal. Read the merged code and use the names those Issues shipped. Where a name below differs from the merged code, the merged code wins. Record the difference in Comments.
- Blocked by 09 for its window-key resolver and parser helper, and by 10 because `skills/koko/SKILL.md` exists only after it. Issues 11, 12, 13 and 15 edit the same parser, resolver and random files, and the relay runs them one at a time.

What exists today (KokoCore):
- `Effect.focus(window:binding:)` is at `Sources/KokoCore/Events/Effect.swift:14-15`, "Raise the window and activate its app". By the batch-order comment at `:3-8`, the focus comes last in a batch. A one-effect batch is trivially in order.
- The core already builds that effect from a tracked window's `key` and `binding`, in `focusShownMember` (`Sources/KokoCore/Workspace/WorkspaceState+Send.swift:85-102`, the effect at `:101`). `focusEffect(on:)` (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:306-312`) calls it after a switch, and `cycleZone` (`Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:11-30`, ⌃⌥⌘C) calls it to focus a window without moving anything. `focusShownMember` also does the bookkeeping at once: `lastFocused` and the focus history (`Send.swift:98-100`). Do not call it from `focusWindow`, and do not call `markFocused` (`WorkspaceState+Activated.swift:61-69`). The reason is in "How to build it".
- `TrackedWindow` (`Sources/KokoCore/Workspace/TrackedWindow.swift:5-15`) holds what the rule reads: `key` (`:6`), `binding` (`:7`), `display` (`:9-12`, the display the window is shown on, or was last shown on), `visibility` (`:13`, `Visibility.swift:3-6`: `.shown(frame:)` or `.parked(lastShown:)`) and `isLeftAlone` (`:14-15`). `WindowKey` is `Sources/KokoCore/Workspace/WindowKey.swift:3-9`. `windows` is keyed by it.
- The `activated` rule is `activate(pid:focusedWindow:)` at `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:28-57`, with its doc comment at `:1-27`. Branch 1 (`:38-43`) handles a shown window: `markFocused`, `focusedWindow` and `focusedDisplay = window.display`, with no effect. The doc comment already says "koko's own focus effects name shown windows, so they take branch 1 and start no switch" (`:25-26`). `focusWindow` relies on that.
- `Event.activated` is at `Sources/KokoCore/Events/Event.swift:18-20`. The exhaustive switch is `apply(_:)` in `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:37-131`, and the `activated` case is at `:73-74`. The `isLaunched` gate is at `:18-23`. The accordion pass and the restore bookkeeping in `handle` (`:24-34`) do nothing for an event that changes no state and returns no restore.
- Invariants (`Sources/KokoCore/Workspace/Invariant.swift`): 4 (`:12-17`) says a window that is not left alone is shown exactly when its workspace is shown, in the normal and building views. It waits while a desk re-assert is pending. 5 (`:18-19`) says show all parks nothing: `showAll` restores every parked window (`WorkspaceState+ShowAll.swift:9-28`). Together they make resolver step 4 equal to the decision's "no display shows its workspace, show all off". There is one exception. While `isDeskReassertPending` is set (a display change seen with the button down), a window of a workspace that has just been hidden can still be shown. Testing visibility focuses that window, which is on screen. A desk test would refuse it. Visibility is the right test for a command whose job is to bring forward a window that is on screen.

What the platform does with the effect (no change here):
- `EffectDispatcher.carryOut` calls `windowSystem.focus(binding)` (`Sources/KokoPlatform/Engine/EffectDispatcher.swift:195-196`). `WindowSystem.focus` is at `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:36-37`. The live one runs `AccessibilityPlan.focus = [.raise, .activateApp]` (`Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:53-54`). That is `kAXRaiseAction`, then `NSRunningApplication.activate()`, which throws when it returns false (`Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:114-121`). A failed focus is only logged (`EffectDispatcher.swift:203-219`).
- Coalescing (`EffectDispatcher.swift:154-170`): a newer restore or park of the same window drops its pending focus (`:161-162`), and any newer focus or `activateKoko` drops every pending focus (`:164`). So a `koko focus` that has not been carried out yet is dropped by a later `zone --window`, `send --window` or switch that touches the same window, or by any later focus. This is one more reason for "use it last".
- macOS reports the focus through the Accessibility focus-changed notification, which sends `activated` at once and again after a scan (`Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:103-107`). It also reports it through NSWorkspace's app-activated notification, after a scan (`:108-111`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:25-43`). That later `activated` is where `focusedDisplay`, the focus border and the bar's lit workspace follow. When the focused display's workspace changes (`targetWorkspace`), `persist` writes the bar snapshot alone (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:49-58`).
- `FakeWindowSystem` records the call as `.focus(LiveBinding)` in `calls` (`Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:39-48`, `:141-143`). It does not send `activated` back, so an Engine test sees the call and no bookkeeping.

How to build it:
- `Event.swift`: add `case focusWindow(WindowKey)` after Issue 09's `sendWindow` and `putWindowInZone`, with a doc comment: "`koko focus`: raise the window with that key and activate its app, when it is tracked, not left alone and shown; otherwise nothing. It changes no state: the `activated` event that macOS's report of the focus causes does the focus bookkeeping, as after a click." Add `case .focusWindow(let key): return focusWindow(key)` to `apply(_:)` in `WorkspaceState+Handle.swift`.
- `WorkspaceState+Activated.swift`: add the rule next to `activate`, as a non-mutating function, so that "changes no state" holds at compile time:
  ```swift
  /// The `focusWindow` rule (`koko focus`) …
  func focusWindow(_ key: WindowKey) -> [Effect] {
      guard let window = windows[key], !window.isLeftAlone, isShown(key) else { return [] }
      return [.focus(window: key, binding: window.binding)]
  }
  ```
  Extend the `activate` doc comment's sentence at `:25-26` to say that `koko focus` names only shown windows too.
- Why there is no bookkeeping in the core, though `focusShownMember` does it: macOS can refuse the activation, or the raise can fail. The refusal is cooperative activation, which `Effect.swift:16-19` notes for koko's own activation, and the failure is only logged. Bookkeeping done at once would then record a focus that never happened. With bookkeeping done only by `activated`, koko's records follow what macOS reports. Two more effects: the event changes no persisted field, so `persist` writes nothing for it (`RuntimeStateChange` `.none`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:16-21`; a landed park folded into the same step is written as for any event), and the reply does not wait on a write.
- The cost: until macOS reports the activation, which comes after the reply, `koko state`'s `focusedDisplay` and the "front window" that `send` and `zone` use without `--window` (Issue 05) still name the old focus. The read model has no focused-window field (Issue 03 gives `focusedDisplay` only), so an agent cannot confirm from `koko state` that the window came forward, except through `focusedDisplay` when the window is on another display. This belongs to the verify gap. Say so in `docs/spec/cli.md`. See Comments for the owner point.
- Resolver: add the `focus` case next to Issue 09's `--window` checks, reusing Issue 09's key lookup (step 2) and left-alone refusal (step 3). Add the visibility check as a small function on `WorkspaceState` next to the rule it mirrors (Issue 05's pattern), for example `isShown(_ key: WindowKey) -> Bool` (true when the window is tracked and its visibility is `.shown`), and have `focusWindow` use it too, as in the sketch above, so the resolver and the rule cannot drift.
- `CommandRequest` gains a `focus` case. It carries the window key, `dryRun` and the optional `ifRevision`, encoded as Issue 04 encodes `switch`, with the key under the same field name Issue 09 uses for `--window`. Add an exact-JSON row for it wherever Issue 04's request encoding is tested. The server builds one Issue 02 mutation from it, as for the other commands.
- No terminal protection (spec, No ask rule): `koko focus` on the agent's own terminal window is accepted. The name prompt and the Engine's prompts are not touched by the reducer (`focusWindow` reads no prompt state). What a prompt panel does when another app takes the keyboard is what it already does after a click elsewhere.
- Invariants: the event changes no state, so all twelve hold trivially. The core tests still call `expectInvariantsHold` (SW-23), and they also assert `state == before`. `WorkspaceState` is `Equatable` (`Sources/KokoCore/Workspace/WorkspaceState.swift:3`).

Random coverage:
- `Tests/KokoCoreTests/Support/RandomEvents.swift`: the header (`:4-22`) requires a branch for every new case. Add "focuses a window by key" to its list. In `hotkeyPress` (doc comment `:168-176`, function `:177-211`), add a small chance of `.focusWindow(key)`, with the key drawn from every tracked key (shown, parked and left alone) and now and then a key no window has (for example `WindowKey(rawValue: 9_999)`). Keep the draws on the `hotkeys` generator, so the other branches' sequences change as little as possible. The simulated desk ignores `.focus` (`apply`, `:397-417`, the `.focus` case at `:413`), and nothing more is needed.
- `Tests/KokoCoreTests/RandomSequenceTests.swift`:
  - The first test's switch over the event (`:143-250`) is exhaustive. Add a `.focusWindow` case. It counts `windowFocuses` when the effects are exactly one `.focus`, and it calls `Issue.record("seed \(seed), step \(step), \(event): focusWindow changed the state")` when `state != before`.
  - Declare the counter with the others (`:64-119`), add `#expect(windowFocuses > 0, "seed \(seed)")` after `:321`, and add "or no window was focused by key" to the doc comment above the test (`:30-55`).
  - Add `.focusWindow` to the second test's catch-all case (`:455-460`).
  - Issues 04-13 add cases to the same switches first, so the line numbers will have moved.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift`: extend Issue 04's CLI input (the one that sends requests through `engine.perform`) with a `focus` request, with a random tracked key and now and then an unknown one. Add no input of its own (spec, Tickets). `EngineRandomSequenceTests` then sees it for its seeds.

Multiple displays:
- The rule and the resolver read the window's own display, so a window shown on the AW2724HF is focused there, whichever display has focus. The reply names the AW2724HF. When macOS reports the focus, `activated` branch 1 makes the AW2724HF the focused display. Status: core-tested on fixture A (`TwoDisplayDesk`, `Tests/KokoCoreTests/Support/TwoDisplayDesk.swift:1-50`: key 1 on the MacBook in Workspace 1, key 2 on the AW2724HF in Workspace 2), resolver-tested on fixture A, Engine-tested on one display.
- Not checked: whether the raise and activation bring a window forward reliably on the other display when the request comes from a terminal that has the keyboard. The hotkeys use the same effect, but no hand check from a terminal exists (decision doc, "What was not checked"). The owner checks it on arrangement A in Release gate item 8. A failure becomes a follow-up Issue, as the gate says. Arrangement B and the lid closed are not tested.

Docs:
- `docs/spec/cli.md`:
  - Add a `focus` section: the synopsis, where the key comes from, the three refusals with their codes, exit codes and exact texts, and the reply, with this example:
    `{"app":"0.4.0 (57)","changed":false,"display":"D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0","dryRun":false,"focusOnly":true,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}`
    Use the reply keys exactly as Issue 04 shipped them.
  - State that `changed: false` is the normal answer, with the reason, and that a dry run checks only the refusals.
  - Add a behaviour "`koko focus` moves the keyboard on purpose". Put it in the section where Issues 04-10 describe what each command does to the keyboard, or as its own behaviour if there is none. It says: the keyboard leaves the terminal; run it last; a later move of the same window or a later focus drops a focus not yet carried out; `focusedDisplay` and the front window follow only after macOS reports the activation; the read model cannot confirm the focus (verify gap).
  - Add the command index row: `focus <window-key>`, "raises a window and gives it the keyboard", `focusWindow`, `no_such_window`, `refused`, Issue 14.
  - Add evidence lines naming the tests below. The hand check is marked not yet run until the Release gate records it.
- `docs/spec/switching-and-show-all.md`, "koko's own focus never starts another switch" (`:161-167`): add one sentence saying that `koko focus` names only shown windows, so its activation takes the same path, with a link to `cli.md`.
- `docs/spec/README.md`: update the counts in the `cli.md` row that Issue 01 adds to the Capabilities table (behaviours by kind, then untested and hand-checked, as the legend at `:44` says).
- `skills/koko/SKILL.md`: add `koko focus <key>` to its commands, and add the rule: "Run `koko focus <key>` last, once `koko state` shows the arrangement you meant, because it takes the keyboard from your terminal. Its reply is `changed: false` and `focusOnly: true`; that is success. `koko state` cannot show whether the window came forward (verify gap)." Add it to the worked example's last step only if Issue 10's example has a natural end for it. Every command in the skill must stay in `cli.md`'s command index (Issue 10).
- `.scratch/cli-evolution/spec.md`, Release gate item 8 (`:321`): before the sentence "Each of Issues 11-15 adds its commands to this item", insert: "`koko focus <key>`, run from a terminal on the MacBook for a window shown on the AW2724HF (arrangement A), raises that window and the keyboard moves to it; record whether macOS refused the activation (Issue 14)." Edit nothing else in spec.md.

Tests: names are sentences written as raw identifiers, and table cases use `@Test(arguments:)` (SW-20). Core tests assert `(state, event) -> (state, effects)` and call `expectInvariantsHold` (SW-23). `FocusWindowTests` is one new suite in its own file (SW-42). Build its single-display desk as `ActivatedTests.oneWorkspace()` does (`Tests/KokoCoreTests/ActivatedTests.swift:35-38`: Terminal's windows 11 and 12, keys 1 and 2), and make a window left alone with `Fixtures.window(_:_:isMinimized: true)` (`Tests/KokoCoreTests/Support/Fixtures.swift:68-76`) in a following observation. For a parked window of a hidden workspace, build the desk as `ActivatedTests.twoWorkspaces()` does (`Tests/KokoCoreTests/ActivatedTests.swift:40-59`: `.newWorkspace`, an observation with the old workspace's windows at the park point, `.setBuildMode(false)`), and do the same on `TwoDisplayDesk` for the resolver's hidden case. For the Engine, copy `launchedEngine()` (`Tests/KokoPlatformTests/EngineEffectsTests.swift:38-49`). Read the window keys from `engine.state.windows` rather than assuming them.

If the build gets too big: it should not. This is one event, one resolver case and one parser case. If the Engine test needs a new helper from Issue 02's suite, add it to that suite and do not split this Issue.

**Test first:**
- `FocusWindowTests."focusWindow on a shown window returns one focus effect and changes no state"`: on the one-workspace desk, with window 12 focused last, `focusWindow(key 1)` returns exactly `[.focus(window: key 1, binding: terminal11)]`. `state == before`, so `lastFocused`, `focusHistory`, `focusedWindow` and `focusedDisplay` are unchanged. `expectInvariantsHold` passes.
- `FocusWindowTests."focusWindow on a parked, left-alone or unknown window changes nothing and returns no effect"` (`@Test(arguments:)`): a parked window of a hidden workspace, a minimized window, and `WindowKey(rawValue: 99)`. Each returns `[]` and `state == before`.
- `FocusWindowTests."focusWindow during show all focuses a window of a hidden workspace"`: after `.showAll`, the formerly parked window gets one `.focus`, and the state does not change.
- `FocusWindowTests."focusWindow while building focuses the window and keeps build mode"`: `desk.view` stays `.building`, and `buildDisplay` is unchanged.
- `FocusWindowTests."focusWindow on fixture A focuses the AW2724HF's window, and the activation that follows moves the focused display there"`: `TwoDisplayDesk.launched()`, then a click on the MacBook's bare desktop (`TwoDisplayDesk.focus(_:in:)`). `focusWindow(key 2)` returns `[.focus(window: key 2, binding: TwoDisplayDesk.notes21)]` with the state unchanged, and `focusedDisplay` is still the MacBook. Then `.activated(pid: 502, focusedWindow: 21)` returns `[]`. Afterwards `focusedDisplay == Fixtures.externalID`, `focusedWindow == key 2`, Workspace 2's `lastFocused` is member 2, and `focusHistory.first` is member 2. `expectInvariantsHold` passes after each step.
- `CommandResolverTests."focus resolves a shown window to focusWindow with its display and focusOnly"`: on fixture A (`TwoDisplayDesk`), with focus on the MacBook, key 2 gives the events `[.focusWindow(key 2)]`, `display == Fixtures.externalID`, `focusOnly == true`, `workspace == nil` and no messages.
- `CommandResolverTests."focus refuses an unknown, left-alone or hidden window as listed"` (`@Test(arguments:)`, fixture A):
  - an unknown key gives `no_such_window` with the tracked keys as choices, ascending (`["1", "2"]` on the plain `TwoDisplayDesk`);
  - a minimized window gives `refused` with "window <key> is left alone" and empty choices;
  - a window of a hidden workspace gives `refused` with "window <key> is not shown; switch to its workspace first" and empty choices.
  - None of them returns events.
- `CommandResolverTests."focus during show all resolves a window of a hidden workspace"`.
- `CommandParserTests."focus takes one window key and the mutation flags"` (table): `focus 12`, `focus 12 --json`, `focus 12 --dry-run --if-rev 68444:13`, `focus --json 12`, and `focus 12 --if-rev 68444:13 --dry-run --json`. Also `focus --help`, which gives the command's help and never calls the transport closure.
- In the suite that holds Issue 04's exact-JSON test of the `switch` request, a `focus` row: a `focus` request for key 12 with `dryRun` true and `ifRevision` `68444:13` encodes on one line with sorted keys, with the key under the field name Issue 09 uses for `--window`, and decodes back equal.
- `CommandParserTests."focus without a whole-number key, with a second key, --display or --window is a usage error"` (table): `focus`, `focus abc`, `focus 0`, `focus -3`, `focus 1.5`, `focus 12 13`, `focus 12 --display main`, `focus --window 12`, `focus 12 --yes`, and `focus 12 --if-rev`. Each one exits 2, and the transport closure is never called.
- `EngineRequestTests."koko focus calls the window system's focus and replies focusOnly with the window's display"`: a trusted, launched Engine from fakes with Terminal's windows 11 and 12, with window 12 focused, and a `focus` request for window 11's key. The reply has `changed: false`, `focusOnly: true`, `display` the laptop's key, the revision unchanged and `messages == []`. Once the effects have run (`engine.finish()`, then `await engine.run()`, which ends with `waitForEffects`, `Sources/KokoPlatform/Engine/Engine.swift:226-232`), `FakeWindowSystem.calls` ends with `.focus(terminal11)` and holds no restore or park from the request. `FakeRuntimeStateFile.writeCount` (`Tests/KokoPlatformTests/Support/FakeRuntimeStateFile.swift:16`) is unchanged.
- `EngineRequestTests."a dry-run koko focus calls nothing and replies as the real run would"`: `changed: false`, `focusOnly: true`, the same `display`, and no new entry in `FakeWindowSystem.calls`.
- `EngineRequestTests."koko focus on a window of a hidden workspace is refused and calls nothing"`: `refused` with the exact text, the revision unchanged, and no new entry in `FakeWindowSystem.calls`.

- [x] Test first: every case named in Test first fails before the change and passes after.
- [x] Guard (passes before and after): `ActivatedTests`, `FocusedDisplayTests`, `FocusedDisplaySwitchTests`, `CycleZoneTests`, `SendTests`, `PutInZoneTests`, `FocusBorderModelTests` and `EngineDispatchTests` pass unchanged. `send --window` and `zone --window` still move no focus (Issue 09's tests pass unchanged).
- [x] `focusWindow` has a `RandomEvents` branch and reaches `RandomEngineRun` as a CLI request. `windowFocuses` in `RandomSequenceTests` is above 0 for the three seeds, no `.focusWindow` changes the state, every other guard counter stays above 0, and the invariants hold at every step. `EngineRandomSequenceTests` passes for its seeds.
- [x] `docs/spec/cli.md` gains the `focus` section, its index row and the "moves the keyboard on purpose" behaviour, as listed in Notes. `docs/spec/switching-and-show-all.md` links to it, and `docs/spec/README.md`'s counts follow.
- [x] `skills/koko/SKILL.md` gains the command and the rule to use it last, with the note that `koko state` cannot confirm the focus, as listed in Notes.
- [x] The spec's Release gate item 8 gains the sentence given in Notes, and nothing else in spec.md changes.
- [x] The typecheck check and the full suite pass.

## Comments

### Open points for the owner

1. **The CLI cannot confirm that a window came forward.** The core records a focus only when macOS reports it (the decision's choice, kept here), and the read model has `focusedDisplay` but no focused window (Issue 03). So after `koko focus` an agent can see the result in `koko state` only when the window is on another display than the one that had focus. A refused activation or a failed raise is only logged. Default taken: accept this as part of the verify gap and say so in `docs/spec/cli.md` and the skill. No field is added. A `focusedWindow` key (a live field, outside the revision key) in `koko state` would close the gap. It would change Issue 03's read model and spec.md's `koko state` list, so it is not done here.

### Delivered 2026-11-24 (branch issue/14-koko-focus-brings-a-window-forward-by-its-key)

`koko focus <key>` raises a shown window by its key: `focusWindow` core event, request, parser, resolver, Engine reply (`focusOnly`, focus call), help, random-sequence coverage, CLI spec, skill and release gate item 8. Fix round after review 1: resolver left-alone case uses a minimized window, show-all case expects the external display, doc-comment and cli.md wording fixes. Tests: typecheck passed; full suite at 48a2df5 passed, 1119 tests in 80 suites, exit=0. Reviews: round 1 APPROVED, round 2 APPROVED.
