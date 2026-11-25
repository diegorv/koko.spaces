VERDICT: APPROVED

Re-review round 2 of the fixes in 0004d68c (`git diff 825a19bf..HEAD`) on branch issue/03-delete-removes-the-workspace-rules.

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | docs/spec/workspaces.md:33 said a delete leaves a rule or preferred display on a free number | resolved | The sentence now reads "a rule or preferred display left on a free number (the Settings window can set one) moves to the old number", the same wording as windows-come-and-go.md:28. Nothing else in the paragraph changed. |
| 2 | No test that deleting an unnumbered workspace removes nothing | resolved | EngineRequestTests "deleting an unnumbered workspace removes no rule and writes no rule fields" (Tests/KokoPlatformTests/EngineRequestTests.swift:2504). `deletingEngine` seeds Slack and Spotify on 3, Chrome on 1, and preferred displays for 3 and 1. The test fills 4 to 9 so "Scratch" gets no number (it checks this), deletes it, then expects one message, no `appRules`/`preferredDisplays` field written, and the settings and the core's rules unchanged. If a regression matched nil to 3, the rules on 3 would be dropped and the field written, so the test can fail. It passes in my run. |
| 3 | The `koko --help` delete paragraph did not mention the removal | resolved | Sources/KokoCore/ReadModel/KokoCommand.swift:133-134: "The app rules and preferred display kept by its number are removed, and the messages list them." KokoCommandTests pass. The line wrap left behind is finding 1 below. |

## Acceptance criteria re-checked

- [met] Docs: `docs/spec/cli.md` (`koko delete`, `rule-set`, `prefer`), `docs/spec/windows-come-and-go.md` (rules by number), ADR-0011 (consequence), `skills/koko/SKILL.md` (the rule-by-number paragraph). — The fixes leave the listed docs as round 1 checked them. They also correct the stale sentence in docs/spec/workspaces.md and add the help sentence. No doc claim conflicts with the code: an unnumbered delete removes nothing, and the new test pins that.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. The targeted tests for the code the fixes touch pass at HEAD 0004d68c: Tests/KokoPlatformTests/EngineRequestTests.swift (91 tests, the new case included) and Tests/KokoCoreTests/KokoCommandTests.swift (48 tests). The fixes touch no e2e code.

## Checks run

- Typecheck: `swift build --build-tests && scripts/lint.sh` under the bounded runner (540 s): exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineRequestTests.swift` (300 s): exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift` (300 s): exit 0.
- The runner stopped no command at its bound (no exit 124). The full suite was not run (deliver runs it).
- I found no regression, no weakened or deleted test, and no scope creep. The fix commit changes only the three files the findings named, plus review.md's Resolution.

## Findings

1. minor — Sources/KokoCore/ReadModel/KokoCommand.swift:135. The rewrap leaves a short line, "focused names the display a", followed by "hotkey acts on. ...", so `koko --help` prints a ragged break in the middle of the sentence. The sentence also leaves out the variants entry, which a delete removes too (the names, zones and seats kept for the number). Fix: reflow lines 133-136 to the paragraph's width, and optionally say "app rules, preferred display and variants".
