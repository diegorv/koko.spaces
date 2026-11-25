VERDICT: APPROVED

Re-review, round 2, of the fixes in 29721f7 (`git diff 89b1cdc..HEAD`) on branch issue/01-display-is-required.

## Previous findings

| # | Finding | Status | Evidence |
| --- | --- | --- | --- |
| 1 | docs/spec/cli.md:628 exit-2 row named only `move-workspace` and `swap` | resolved | The row now reads "a display-scoped command (`switch`, `move-workspace`, `swap`, `delete`, `new`, `template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat`, `unseat`) without `--display` (with `--dry-run` too)". That is the 11 commands of the Issue plus the two that already required it. The rest of the row is unchanged. |
| 2 | docs/spec/build-mode-and-templates.md:223 still said "the focused display by default" | resolved | Now reads "(`--display`, required; `focused` names the focused display)". A grep of docs/spec, skills/koko/SKILL.md and KokoCommand.swift for "focused display by default" or "(the default" finds no stale CLI default (the remaining "the default" hits are about the default variant and a dialog button). |
| 3 | KokoCommand.swift:147 bad wrap before "variant-rename" | resolved | The paragraph is re-wrapped and "koko variant-rename" sits on one line. The diff changes only line breaks, the words are the same. No test asserts this paragraph's exact text. KokoCommandTests pass (36). |
| 4 | .scratch/cli-evolution/spec.md:103 Contract still said `focused` is the default | resolved | It now has "(replaced by explicit-cli Issue 01: `--display` is now required)". The finding was optional, and the edit keeps the historical text and adds the pointer. |

## Acceptance criteria re-checked

- [met] The help (`KokoCommand.help`): each usage line shows `--display <display>` as required (no brackets), and the paragraphs say "--display is required; focused names the display a hotkey acts on" instead of "(the default: …)". `KokoCommandTests` updated. — The re-wrapped variant-* paragraph still carries "--display is required; focused names the display a hotkey acts on" (split across a line break, as before). `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift` exit 0, 36 tests passed. That includes the tests asserting no `[--display`, no "by default" and no "the default".
- [met] `docs/spec/cli.md`: each command's section, the `--display` bullet, the command table; a line in the CLI spec's decisions that this replaces the "defaults to the focused display" rule (cite this Issue). — The exit-code table row, the gap the previous review found, now lists every display-scoped command. The other parts were verified in round 1 and these fixes do not touch them.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The fixes changed only KokoCommand.swift in code, and its test file passes (KokoCommandTests, 36). The typecheck `swift build --build-tests && scripts/lint.sh` exit 0. The e2e files are unchanged since round 1, which ran them. The full suite is deliver's to run.

## Findings

None open or new.

- Regressions and scope: the fix commit touches only the four places the findings named, plus the Resolution section of review.md. No test was changed, weakened or deleted.
- Checks run: typecheck `swift build --build-tests && scripts/lint.sh` (bound 540 s) exit 0; `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift` (bound 300 s) exit 0, 36 tests passed. The runner stopped no command at its bound (no exit 124).
- Not run: the full suite (deliver's), and the re-wrapped help with the installed CLI by hand.
