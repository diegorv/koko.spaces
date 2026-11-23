# 14: koko focus brings a window forward by its key

**What to build:** `koko focus <window-key> [--json] [--dry-run] [--if-rev <revision>]` raises the window with that key and activates its app, so the window an agent arranged is the one the owner sees. It uses Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes. `state.json` and `settings.json` keep their shape.

- An unknown key is `no_such_window`, with the choices Issue 09 gives.
- A left-alone window is `refused` with "window <key> is left alone".
- A window whose workspace no display shows (show all off) is `refused` with "window <key> is not shown; switch to its workspace first", as `zone --window` is (Issue 09).
- Otherwise the window is raised and its app activated. The keyboard moves to it, away from the agent's terminal. That is the purpose of the command, and the skill says to use it last.
- The reply: `focusOnly: true`, `display` the window's display, `changed: false`, because focus is not in the revision key (spec, Revision).

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, a new or existing focus rule file in Sources/KokoCore/Workspace/, the command parser, request and resolver from Issues 01, 04 and 09 (KokoCore, find them by type name), Tests/KokoCoreTests/ (a focus test suite), Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, skills/koko/SKILL.md

**Blocked by:** 09, 10

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Commands, Window key, Reply) and Implementation Decisions (Focus), and Owner answers (second round). The full contract is in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N4, and the owner's yes in `work/owner-answers-2026-11-23-cli-additions.md` (answer 6).
- Line numbers are from main at 85141a6, before Issues 01-10. Find the code by the names given if it moved.
- `Effect.focus(window:binding:)` is at `Sources/KokoCore/Events/Effect.swift:15`. The core already builds it from a tracked window's `key` and `binding`, for example `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:101`.
- One new core event, for example `focusWindow(WindowKey)`, returns that effect and changes no state. The `activated` event that follows does the focus bookkeeping, as after a click, so `focusHistory`, `focusedDisplay` and `lastFocused` change only through it.
- It gets a `RandomEvents` branch and a `RandomSequenceTests` counter. Issues 12, 13 and 15 edit the same two files, and the relay runs them one at a time.
- Not checked: whether the effect raises a window reliably on another display when the request comes from a terminal. The owner checks it by hand (Release gate item 8, arrangement A), and a failure becomes a Comment here.

**Test first:**
- `"focusWindow on a shown window returns one focus effect and changes no state"` (`expectInvariantsHold` passes)
- `"focusWindow on a parked, left-alone or unknown window changes nothing and returns no effect"`
- `CommandResolverTests."focus refuses an unknown, left-alone or hidden window as listed"` (fixture A)
- `EngineRequestTests."koko focus calls the window system's focus and replies focusOnly"` (`FakeWindowSystem.calls` holds the focus call; `changed: false`, `display` the window's display)
- `CommandParserTests."focus takes one window key and the mutation flags"` (a missing or non-numeric key is a usage error, and the transport closure is never called)

- [ ] Test first: every case above fails before the change and passes after.
- [ ] Guard (passes before and after): the existing `SendTests`, `PutInZoneTests` and activation tests pass unchanged; `send --window` and `zone --window` still move no focus.
- [ ] The event has a `RandomEvents` branch and reaches `RandomEngineRun` as a CLI request; its counter is above 0 and the invariants hold at every step.
- [ ] `docs/spec/cli.md` gains the command and its index row, and its Focus section says `focus` moves the keyboard on purpose.
- [ ] `skills/koko/SKILL.md` gains: use `koko focus` last, once the arrangement is verified, because it takes the keyboard from the terminal.
- [ ] The spec's Release gate item 8 gains the command.
- [ ] The typecheck check and the full suite pass.

## Comments
