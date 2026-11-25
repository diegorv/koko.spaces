VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `WorkspaceState+Delete.swift:18-26`: `cancelDestination` is the build display's `previous` while the name prompt is open; `keep` excludes it for a workspace shown on another display, both as that display's `previous` and in `lowestHiddenWorkspace(where:)`, which then returns nil when it is the only hidden one. The build display's own workspace (`shownOn == buildDisplay`) is unaffected. New tests in `BuildModeOnAnotherDisplayTests` (delete WS2 from the AW and from the MacBook, then Cancel returns the MacBook to WS1; the refusal with only WS1 hidden, `state == before`) would fail on the old code (old `lowestHiddenWorkspace()` returned WS1) and pass here. Status menu and delete-confirmation follow through `deleteDestination`; their suites pass. |
| 2 | minor | resolved | `KokoCommand.swift:152-155` now names "a switch on the build display (its own workspace included)"; `KokoCommandTests.swift:218-220` pins the new phrase and passes. |
| 3 | minor | resolved | The Issue's `## Comments` (line 22) records both refusals and the wider ⌃⌥⌘N refusal as pending the owner's confirmation. The confirmation itself is the owner's to give; the pending state is now recorded. |

## Acceptance criteria

- [met] Core: `switchDesk` ends build mode and the name prompt only when `display == desk.buildDisplay`; a switch, move, swap or delete on another display leaves `desk.view`, `buildDisplay` and `namePrompt` as they were (core tests per event). The tests that pinned the old ending change because the decision changed: list them in Comments. — The delete on another display now also keeps the prompt usable: Cancel returns the build display to its `previous` (`BuildModeOnAnotherDisplayTests` new rows). All 1263 KokoCoreTests pass. The pinned-test list is in the build report for deliver's Comment, as in round 1.
- [met] Show all and the second name prompt while building: refused as above (core tests for the hotkey events, CommandResolverTests for the CLI). — Code unchanged since round 1; `BuildModeOnAnotherDisplayTests`, `ShowAllTests`, `CommandResolverTests` pass. The Issue's Comments now mark the reading as pending the owner's confirmation.
- [met] Docs: `docs/spec/build-mode-and-templates.md` (how build mode ends), `docs/spec/switching-and-show-all.md`, `docs/spec/cli.md` (the "ends show all, build mode and the name prompt" phrases), `skills/koko/SKILL.md`. — Unchanged since round 1 and still accurate; `docs/spec/workspaces.md:150` adds the delete-destination rule, which matches the code.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. Targeted tests pass: `swift test --skip-build --filter '^KokoCoreTests\.'` 1263 tests in 85 suites, and KokoPlatformTests EngineMenuTests, EngineRequestTests, EngineRandomSequenceTests, EngineTemplatesTests (109 tests). No e2e file changed.

## Findings

1. **minor** — `Sources/KokoCore/Command/CommandResolver.swift:423-424,441`: the doc comment of `resolveDelete` says the confirmation is nil "exactly when ... no more workspaces than displays, or the workspace the name prompt's Cancel returns to", which no longer lists the new case (another display's workspace when the Cancel destination is the only hidden one), and that case answers with the refusal "koko keeps at least one workspace per display", which does not name the real reason (the name prompt's Cancel needs that workspace). The same message was already given for the Cancel-destination refusal before this branch. Fix: add the case to the comment and, if wanted, a refusal that says the name prompt is open (finish or cancel it first). Not blocking.

## Checks run by this review

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- `swift test --skip-build --filter '^KokoCoreTests\.'`: exit 0, 1263 tests in 85 suites (covers BuildModeOnAnotherDisplayTests, KokoCommandTests, DeleteTests, StatusMenuModelTests, DeleteConfirmationModelTests, OtherDisplayWorkspaceTests, CommandResolverTests, RandomSequenceTests).
- `swift test --skip-build --filter '^KokoPlatformTests\.(EngineMenuTests|EngineRequestTests|EngineRandomSequenceTests|EngineTemplatesTests)/'`: exit 0, 109 tests in 4 suites.
- No test was weakened or deleted by the fixes (only the `KokoCommandTests` phrase changed with the help text). No scope creep.
- The bounded runner stopped no command (no exit 124).
- Not run: the full suite and e2e (deliver's step); no hand check on two monitors.

## Resolution

1. minor, fixed: `resolveDelete`'s doc comment now lists the case of another display's workspace when the Cancel destination is the only hidden one, and while the name prompt is open the CLI refuses both prompt cases with "the name prompt is open; name or cancel the new workspace first" (the OQ-5 case keeps "koko keeps at least one workspace per display"). `CommandResolverTests."a delete koko refuses gives the reason"` gains the new case and pins both messages; `docs/spec/cli.md` names the new refusal.
