VERDICT: APPROVED

## Previous findings (review-2.md)

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | rejection stands (left for the owner) | No code change; the Resolution explains that both remedies need the installed app (Accessibility focus on Finder's desktop element) or an owner decision (accepting the residual). That holds: neither can be verified or decided in this run. The residual (a Finder window parked in another workspace may hold the keyboard after the last send) stays tied to the `scripts/smoke.sh prompts` criterion, which only the owner can run. See "Residual for the owner" below; it is not a blocker for this branch: the desk jump the round 1 blocker described is fixed and tested. |
| 2 | minor | resolved | `WorkspaceState+Send.swift:52-54`: the flag is set only when `member.app != .finder`; Finder is still activated. Test `SendTests.swift:210` ("sending a Finder window as the last shown member leaves the next activation free to switch"), two arguments: after the last send of a Finder window, a Terminal or Finder activation of a window parked in workspace 2 switches the desk and focuses it. By reading, the old code sets the flag, and the next activation (any pid under the old clearing rule) takes the `followsFinderActivation` return at `WorkspaceState+Activated.swift:51-54`, so `desk.active == workspace2` fails for both arguments. Passes now (run here). |
| 3 | nit | resolved | `WorkspaceState+Activated.swift:26-28`: the flag is read and cleared only when a tracked window with that pid has `fingerprint.app == .finder`. Test `SendTests.swift:188` ("another app's activation before Finder's leaves the Finder activation pending"): a late Terminal activation after the last send, then Finder's activation of window 31 parked in workspace 2 yields no effect and the desk stays on workspace 1. Under the old rule the Terminal activation clears the flag and Finder's switches to workspace 2, so the test fails before the fix. Passes now. Doc comments at `WorkspaceState.swift:38-42` and `WorkspaceState+Activated.swift:19-24` match the code. |
| 4 | nit (round 1) | rejection stands | Unchanged since review-2: `focusEffect` in `WorkspaceState+Switch.swift` is untouched, per the Issue's note "The new case is that empty result only". |

## Acceptance criteria

- [met] Test first (SW-20): a reducer test where the active workspace's only shown member is sent away yields the park and an effect that activates Finder; with another shown member left it still focuses that member, as today. — `SendTests.swift:137` (park + `.activateApp(.finder)`) and `SendTests.swift:87` (park + focus of the next member) are unchanged and pass; the new test at `:210` also asserts the last send of a Finder window still ends with `.activateApp(.finder)`. SendTests 13/13 pass (run here, exit 0).
- [not met] After install, the focus check in `scripts/smoke.sh prompts` passes. — Not run: it needs the installed app (owner or deliver). The fixes narrow when the flag is set and cleared and do not change the effects of the last send, so the front app after the last send is still Finder; the residual of finding 1 remains for the owner's smoke run.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings and `scripts/lint.sh` exit 0, both run here. Targeted test files pass (see Other checks). The full suite is deliver's to run.

## Findings

1. **nit** — `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:26-28`. Finder is recognized only through a tracked Finder window, so when Finder has no tracked window its activation leaves the flag set; the flag then outlives any later switch or send until Finder's next activation, which switches nothing once if it names a Finder window parked in another workspace. This is the known limit the Resolution records; rare, visible and recoverable (a second activation switches). Fix, only if the owner sees it: also clear the flag on the next `switchTo` or send.

## Other checks

- Tests run here with `scripts/test-file.sh`, each read from its own exit status (all exit 0): KokoCoreTests SendTests 13/13, ActivatedTests 10/10, RandomSequenceTests 4/4; KokoPlatformTests EngineDispatchTests 22/22, EngineRandomSequenceTests 3/3.
- No test weakened or deleted: the fix diff (`fef9cd3..HEAD`) changes 3 lines of logic in `WorkspaceState+Send.swift` and `WorkspaceState+Activated.swift`, doc comments, and adds two tests to `SendTests.swift`; the EngineDispatchTests asserting `isFinderActivationPending` (`:208`, `:237`) send a Terminal window and still pass.
- Scope: only the send and activated rules, the flag's doc and SendTests. No scope creep. The ledger was not touched.

## Residual for the owner

Review-2 finding 1, rejection stands: after the last send, `activateApp(.finder)` may bring forward a Finder window parked in another workspace and make it key (`Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:51-54` only records no focused window), so typing may go to an invisible window. Check it in the owner's `scripts/smoke.sh prompts` run; then either focus Finder's desktop through Accessibility without raising a Finder window, or record the owner's acceptance in `docs/decisions/` and the Issue.
