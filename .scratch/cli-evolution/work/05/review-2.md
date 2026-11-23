VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | `resolveZone` traps on `Int.min - 1` from a socket request | resolved | CommandResolver.swift:99 is now `guard number >= 1, zones.indices.contains(number - 1)`. Short-circuit evaluation means the subtraction never runs for `number < 1`. `CommandResolverTests."zone below 1 gives no such zone"` (`@Test(arguments: [0, -1, Int.min])`) expects `no_such_zone` with choices `["1","2"]`, and it passes in my run (18 tests, exit 0). The reply message is `"No zone \(number)"`, the same form as for a zone past the layout. |
| 2 | minor | No test covers the `.send` routing branch in `Engine.reply(to:app:)` | resolved | `EngineRequestTests."koko send 2 sends the front window and answers after the write"` (EngineRequestTests.swift:711-746) calls `engine.reply(to: .send(workspace: "2", isDryRun: false, ifRevision: nil), app:)`. It holds the state write and checks that the reply comes after it (`[.stateWritten, .replied]`), plus `changed`, a new revision, `display == laptop`, empty `messages`, `!isDryRun && !isFocusOnly`, and a `.park(terminal11, _)` effect. If `.send` were routed to `resolveZone`, the reply would not be a send mutation with a park, so the test would fail. It passes in my run (30 tests, exit 0). The `--dry-run`/`--if-rev` flags on send are still untested end to end (see finding 1 below). |
| 3 | nit | cli.md claims the busy-state behaviour is `tested` without send/zone evidence | resolved | cli.md:94 now says the claim "is inferred, not tested for send and zone" and cites `EngineRequestTests."a switch while the name prompt is open closes it, as the hotkey does"`, which exists at EngineRequestTests.swift:651. Both new tests are on the Evidence line. |
| 4 | nit | `resolveSend` does not mirror the rule's `mainDisplay` guard | rejection stands | Round 1 asked for no change: the case is theoretical (a launched desk always has a main display) and discovery.md records it. The code is unchanged (CommandResolver.swift:83). |

## Acceptance criteria re-checked

- [met] Test first: every case named in Notes fails before the change and passes after. — The fixes add two tests and change no existing ones (`git diff 8b6ab27..HEAD -- Tests` only adds lines). The Int.min case traps before the guard (the round-1 probe and the fix report's signal 5) and passes after. Both files pass in my runs: CommandResolverTests 18 tests and EngineRequestTests 30 tests, each exit 0.
- [met] `docs/spec/cli.md` gains `send` and `zone`, as listed in Notes. `docs/spec/send-and-hotkeys.md` links to it from both sections. — The only cli.md change in this round is to the busy-state sentence and the Evidence line (cli.md:94, 98). Everything round 1 verified is still there. send-and-hotkeys.md was not touched.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run by me. The targeted test files of the code the fixes change pass (above). The full suite (`swift test`) is the deliver step's to run.

## Findings

1. nit — Tests/KokoPlatformTests/EngineRequestTests.swift:711 — the new send test always passes `isDryRun: false, ifRevision: nil`. If the `.send` branch at Engine+ReadModel.swift:27-30 dropped its `isDryRun`/`ifRevision`, no test would catch it. The fix report already says this. The forwarding is three visible lines, the same as for `zone` and `switch`, so this is optional: add a send `--dry-run` case that expects `isDryRun` and no state write.

## Other checks

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/CommandResolverTests.swift`: exit 0, 18 tests.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineRequestTests.swift`: exit 0, 30 tests.
- Scope of the fix commit cfc29a5: CommandResolver.swift (one guard and a comment), the two test files (additions only), docs/spec/cli.md and the review's Resolution. There is no scope creep, and no test was weakened or deleted.
- Not checked: the full suite (deliver runs it), and no hand check in the real app.
