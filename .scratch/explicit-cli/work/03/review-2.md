VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | blocker | `focusDisplay` keeps a stale bare-desktop click, so koko's activation on an empty display pulls the focus back | resolved | Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:72 sets `desktopClickDisplay = nil`, as `switchDesk` (:43) and the move and swap rules do. The new `FocusDisplayTests` case "focusDisplay forgets a bare-desktop click, so koko's activation keeps that display" runs the exact sequence from the review (bare-desktop click on the MacBook, `focusDisplay(external)`, `.activated(pid: 9999, focusedWindow: nil)`) and asserts `focusedDisplay == external`. Without the fix, `activate` (WorkspaceState+Activated.swift:36) would set it back to the MacBook, so the test cannot pass while the bug stays. `RandomSequenceTests`' `others` comparison now resets only `desktopClickDisplay` in addition, so the "nothing but the focus changes" check is still strict about everything else. cli.md:280 now says the command forgets the click. Passes in my run. |
| 2 | nit | Refusal prints the display key unquoted | resolved | CommandResolver.swift:71 prints `koko focus-display '<key>'`; CommandResolverTests:167 and EngineRequestTests:600 assert the quoted form; cli.md:79 template matches. No other copy of the message (grep for "to go there" over Sources, Tests, docs, skills, e2e/src). The quotes are shell quoting around the same selector the criterion names, so the criterion's message is still met. |

## Acceptance criteria re-checked

- [met] `koko switch <ws> --display X` where another display Y shows `<ws>`: `refused` (exit 4), message `"\(workspace.name) is shown on \(Y name); use koko move-workspace or koko swap to bring it to \(X name), or koko focus-display \(Y selector) to go there"`, with and without `--dry-run`; no event is sent (CommandResolverTests, EngineRequestTests). — CommandResolver.swift:68-73 refuses before building any event; the selector is now shell-quoted (`'<key>'`), which is the same selector. CommandResolverTests and EngineRequestTests (both dry-run cases) pass in my run.
- [met] `focus-display` sends a new `Event.focusDisplay(DisplayID)` whose rule sets `focusedDisplay` and returns `focusEffect(on:)` only: it ends no mode, parks and restores nothing, changes no `shown`/`previous`. Core test: during show all and in build mode, nothing but the focus changes. Reply: `changed: false`, `focusOnly: true`, `display` the named display. An unknown display: `no_such_display` with choices. — the rule (WorkspaceState+Switch.swift:70-74) now also clears `desktopClickDisplay`, which is transient focus bookkeeping, not a mode, a park or `shown`/`previous`. FocusDisplayTests (6 cases, including show all and build mode) and EngineRequestTests pass in my run.
- [met] `EventLogLine` prints `focusDisplay <key>` (test); the random sequences (`RandomEvents`, `RandomSequenceTests` exhaustive switches, `RandomEngineRun`) include the new event/command with a guard counter, drawn without shifting the seeds. — the fixes changed only the `others` comparison in RandomSequenceTests (one added line); RandomSequenceTests and EngineRandomSequenceTests pass in my run, guards intact.
- [met] Docs: `docs/spec/cli.md` (`koko switch` refusal, new `koko focus-display` section, table, exit codes), `docs/spec/switching-and-show-all.md` (CLI vs hotkey for a workspace shown elsewhere), `skills/koko/SKILL.md` (the `focusOnly` rules and the worked example's step 2), `KokoCommand.help`, e2e driver (`contractCommands`, a `focusDisplay` method; `switch` callers that relied on `focusOnly`). — cli.md:79 and :280 follow both fixes; no other doc quoted the old message or the "does not forget" sentence.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — targeted tests of the code the fixes change pass (below), and the typecheck passes; the full suite is deliver's to run.

## Findings

1. **nit** — Sources/KokoCore/Workspace/WorkspaceState.swift:46-48. The `desktopClickDisplay` doc lists what ends a click ("A mouse-down on a window, a switch, `newWorkspace`, `cancelNewWorkspace`, a relaunch and that display going away end it too"); `focusDisplay` now ends it as well and is not listed (nor are the pre-existing move and swap rules). Fix: add "a focus-display" to that list, or leave it; behavior is correct.

## Other checks

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- `swift test --skip-build --filter '^(KokoCoreTests\.(FocusDisplayTests|RandomSequenceTests|CommandResolverTests|FocusedDisplayTests)|KokoPlatformTests\.(EngineRequestTests|EngineRandomSequenceTests))/'`: exit 0 (88 tests in 4 suites, 69 tests in 2 suites).
- No command hit the runner's bound (no exit 124).
- Scope: the fix commits touch only the rule, the resolver message, their tests and the two cli.md sentences. No test was weakened or deleted.
- Not run: the full suite (deliver's), the e2e lane (no e2e test asserts the message or the click), and nothing on real displays.

## Resolution

1. Fixed: the `desktopClickDisplay` doc in WorkspaceState.swift now lists a focus-display among what ends a bare-desktop click. The move and swap rules were left out of this doc before this Issue, so they stay as they are (out of scope).
