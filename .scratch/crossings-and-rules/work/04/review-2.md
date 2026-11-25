VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `Engine.swift:385-395`: for an `.observed` event, `parkedByEvent` now records each `.park` of a window that `before.windows` did not hold. The newcomer a rule without `switch` parks is therefore recorded, and `isReadBeforeKokoParked` (`Engine.swift:497-504`) drops the scan's paired `.activated` (`parkedAt >= scanAskedAt`), so activate branch 4 never runs. Re-parks of known windows are still not recorded, which keeps the Issue 22 behavior. The new test `EngineObservingTests."a ruled window parked by the scan is not switched to by the scan's activation of its app"` follows the live path: arrangement A, a hidden numbered workspace, `setAppRule` without switch, `frontmostWindow = 31`, `requestScan(thenActivate: 601)`. It asserts the window is parked and that `desk.shown` and `focusedDisplay` are unchanged, and it can fail: the previous review's probe on the same setup showed `desk.shown` changing without this change. It passes here. `windows-come-and-go.md:21` now describes the mechanism correctly. |
| 2 | major | rejection stands | The previous review allowed either route: "get the owner's call, or record it as a known limit in windows-come-and-go.md". The fix step took the second. `windows-come-and-go.md:21` states the limit: the keyboard stays with the parked window off screen, while koko's focused window and border stay on the old one, until the next click or focus change. This matches the code: `followAppRules` returns nil focus, as the Issue's literal "no focus effect" requires. The follow-up decision is not tracked anywhere the owner looks (finding 1 below). |

## Acceptance criteria

- [met] Core: `followAppRules` without `switch` returns no `switchDesk` and no focus effect; a window of a hidden workspace is parked; a window of a workspace shown on the other display is restored there; `focusedDisplay` and `desk.shown` are unchanged; the HUD `.announce` above (core tests per case). Tests that pinned the switch (`AppRulesTests` ~:215, :237) change because the decision changed: list them in Comments. — The core is unchanged since the first review, where this was met. The live Engine path now also keeps `desk.shown` and `focusedDisplay` (`EngineObservingTests` new test, passing).
- [met] Docs: `docs/spec/windows-come-and-go.md` (rules, and the torn-out tab case: a tab torn out of a ruled browser now joins the rule's workspace and, when that is hidden, is parked; say so as a known limit), ADR-0011 (consequences), `docs/spec/cli.md` (`rule-set`, `rules`), help, `skills/koko/SKILL.md` (rule paragraphs). — `windows-come-and-go.md:21` no longer makes a false claim: it names the Engine mechanism and its evidence test, and it records the keyboard known limit. The other docs are unchanged since the first review.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. The targeted tests pass: the Engine platform suites (see Checks run). No core or e2e file changed in this round.

## Findings

1. **minor**: `docs/spec/windows-come-and-go.md:21`. The keyboard known limit says "owner's call pending", but the pending decision is recorded only there and in `work/04/review.md`. `docs/decisions/open-questions.md` does not mention it, so the owner may never be asked. Fix: add an entry to `docs/decisions/open-questions.md`, or name it in the Issue's Comments. The entry should ask whether a rule without `switch` that parks the frontmost newcomer should hand the keyboard back (`focusEffect(on: focusedDisplay)` or `.activateKoko`).

## Checks run

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- Platform batch 1: `swift test --skip-build --filter '^KokoPlatformTests\.(EngineObservingTests|EngineRequestTests|EngineSettingsTests|EngineTests|EngineRandomSequenceTests|EngineDispatchTests|EngineEffectsTests|EngineEveryDisplayTests)/'`, exit 0, 178 tests in 8 suites passed. This batch includes every test file that uses `requestScan(thenActivate:)` (`EngineObservingTests`, `EngineEveryDisplayTests`, and `RandomEngineRun` through `EngineRandomSequenceTests`).
- Platform batch 2, the other suites that go through `Engine.process`: `swift test --skip-build --filter '^KokoPlatformTests\.(EngineRuntimeStateTests|EnginePointerTests|EngineHotkeyTests|EngineMenuTests|EngineTrustTests|EngineBarSnapshotTests|EngineTemplatesTests|EngineVariantsTests)/'`, exit 0, 106 tests in 8 suites passed.
- No command was stopped at its bound (no exit 124).
- Not run: the full suite and e2e (deliver's), the core batch (no core file changed in this round), and any on-screen or two-monitor check (owner-only). I did not revert the fix to watch the new test go red. Its red state rests on the first review's probe, which used the same setup.

## Resolution

1. Fixed (the review's second route): the open question is in the Issue's Comments, asking whether a rule without `switch` that parks the frontmost newcomer should hand the keyboard back with `focusEffect(on: focusedDisplay)` or `.activateKoko`. Not added to `docs/decisions/open-questions.md`, because that file is a record of questions the owner has answered ("Every one is now answered by the user"), and an open entry would break that.
