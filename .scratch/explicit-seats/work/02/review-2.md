VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Tests/KokoCoreTests/Support/RandomEvents.swift:447-457`: `gatherAfter` now starts with `guard Bool.random(using: &gathersAfterVariants) else { return event }`, so half the variant changes set no `pendingGather` and leave seated apps' windows in hidden workspaces for later events. The new stream is seeded on its own (`seed ^ 0x94D0_49BB_1331_11EB`, line 167) and takes no draw from the other generators. The panel's own Gather path (line 584) is untouched. No counter was weakened or removed: `RandomSequenceTests` still asserts `gathers > 0` and the other counters, and its 4 tests pass. The header comment (line 23) and the doc comment match the code. |
| 2 | minor | resolved | `Sources/KokoCore/ReadModel/KokoCommand.swift:163-174`: the paragraph is rewrapped. The longest line in the help block is now 83 characters with the 8-space source indent, so 75 printed columns. Only the wrapping changed, not the words. `KokoCommandTests` (45) passes. |
| 3 | nit | resolved | `docs/spec/cli.md:436` now says the client adds `"gather":true` to the request line only when given, matching the `--seat` paragraph. |

## Acceptance criteria re-checked

- [met] CLI: `koko variant <v> --gather` (with `--workspace` once explicit-cli 07 is in, else `--display`); the reply lists each gathered window in `messages` ("gathered window <key> (<app>) from <workspace name>") and `changed` is true when one moved (CommandParserTests, EngineRequestTests, dry run included). — The fixes change only the help's wrapping and a cli.md clause, not the parser, resolver or engine, so round 1's evidence still holds. The help still names `--gather` and the "gathered window <key> (<app>) from <workspace>" line, and KokoCommandTests passes.
- [not met] Build mode: after choosing a variant in the panel, when gathering would move at least one window, the panel shows "N windows of seated apps are in hidden workspaces" with a Gather button that sends the gather; choosing the variant alone gathers nothing. A core or model test for the count; the button is checked by hand. — This is owner-only. The fixes do not touch the panel code, and round 1's model and core tests for the count stand. The hand check of the SwiftUI button is the owner's and is not recorded yet.
- [met] Docs: `docs/spec/build-mode-and-templates.md` (A variant change), `docs/spec/cli.md` (`koko variant`, `variant-delete`), help, `skills/koko/SKILL.md` (the seat rule saying applying a variant gathers). — The help paragraph is rewrapped with the same words. cli.md:436 adds the request-line key. No other doc changed since round 1.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The targeted tests pass: RandomSequenceTests (4) and KokoCommandTests (45). The typecheck `swift build --build-tests && scripts/lint.sh` exits 0, and so does `cd e2e && bun run typecheck`. The full `swift test` and `bun test` are deliver's to run.

## Checks run (each under the relay runner, exit status read directly)

- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `cd e2e && bun run typecheck`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift`: exit 0, 4 tests.
- `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift`: exit 0, 45 tests.
- The runner stopped no command at its bound.
- Not run: the full suite (deliver's), and the panel by hand (owner).

## Findings

No new findings, and none still open. One note that is not a finding: no counter asserts that a sequence reaches a state where a seated window stays in a hidden workspace while later events run. This follows from the 50% draw over many variant changes per seed, as the fix report says. Round 1's fix asked for no such counter.
