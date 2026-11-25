VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | No test pins the seat line for a seated send during show all | resolved | `Tests/KokoCoreTests/SendTests.swift:534-573` (commit b7ef89b9): the show-all test now runs target x isSeated (4 cases). Seated, it seats `com.apple.Terminal` in the target's last zone and expects `[.announce("com.apple.Terminal went to zone \(zones.count) (seat) of Mail")]` for the hidden target and `[.restore(...)] + seatLine` for the AW's. The state is in `.showAll` when it sends, so an early return for show all that drops the line fails both seated cases. The unseated cases keep their old exact asserts (`[]` and `[.restore(onTheExternal(vimFrame))]`), so nothing was weakened. `scripts/test-file.sh Tests/KokoCoreTests/SendTests.swift`: exit 0, 22 tests, the show-all test "with 4 test cases passed". |
| 2 | nit | `send-and-hotkeys.md` section tagged hand-checked while the HUD seat line is not; Evidence line missing the seat tests | resolved | `docs/spec/send-and-hotkeys.md:107` now says the HUD line is not hand-checked yet; `:117` cites the SeatsTests fixture A test (exists at `SeatsTests.swift:723`), `SendTests` "sendWindow between hidden workspaces keeps the window parked" (`SendTests.swift:505`) and the show-all test. |

## Acceptance criteria re-checked

- [met] Core: a send that places the window by its app's seat returns `.announce("<app> went to zone <n> (seat) of <workspace name>")`, with the zone's number; no announce when no seat placed it (core tests for a shown and a hidden target). — The fix adds show-all coverage for both a hidden and a shown target, seated and unseated (`SendTests.swift:534-573`), on top of the round-1 evidence; SendTests passes (exit 0, run by me). Source untouched since round 1.
- [met] Docs: `docs/spec/send-and-hotkeys.md`, `docs/spec/cli.md` (`koko send` reply), `skills/koko/SKILL.md` (send into a seat). — The fix only edits `send-and-hotkeys.md:107,117`; the bullet stays correct and the cited tests exist. `cli.md` and `SKILL.md` unchanged since round 1.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. The fix changes only `SendTests.swift` (and a doc); its test file passes (exit 0). Typecheck `swift build --build-tests && scripts/lint.sh` exit 0. No e2e file changed since round 1, which ran `bun run typecheck` (exit 0).

## Checks run

- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/SendTests.swift`: exit 0 (22 tests).
- No command was stopped by the runner at its bound.
- Scope: the fix diff (`c5ff6466..HEAD`) touches only `Tests/KokoCoreTests/SendTests.swift`, `docs/spec/send-and-hotkeys.md` and `work/04/review.md`; no source change, no test removed.
- Not checked: the HUD seat line by hand on two monitors (owner-only).

## Findings

None open or new.
