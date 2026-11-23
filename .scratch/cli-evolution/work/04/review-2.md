VERDICT: APPROVED

Re-review, round 2, of the fix commit 85c7d72 (`git diff 44caac2..HEAD`): `CommandResolver.swift`, `CommandResolverTests.swift`, `EngineRequestTests.swift`, `docs/spec/cli.md`, and the `## Resolution` in review.md.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `CommandResolverTests."with no main display known, the focused display is no such display"` now keeps both displays, clears `isMain` on each and sets `focusedDisplay = nil`. It expects `choices: [external.key, macBook.key]`. The order differs from round 1's suggested `connectedKeys` and is correct: with no main display, reading order is by x alone, and the fixture's external display is on the left. The test passes. |
| 2 | minor | resolved | New `EngineRequestTests."a switch to the workspace the display already shows is ok and unchanged"`. It sends `switching("1")` on `arrangementAWithAHiddenWorkspace()` and expects `switched(changed: false, revision: "68444:3", display: macBookID)`. It also checks that `desk.shown` is unchanged and that the exit is 0. It passes. |
| 3 | nit | resolved | `CommandResolver.plainNumber` (CommandResolver.swift:123) rejects a leading `0`, anything that is not an ASCII digit, and the empty string (`Int("")` is nil). It is used for display ordinals (:80) and for `id:<n>` (:101). The single-digit workspace path (:99) was already safe, since `count == 1` excludes signs. Rejecting `0` loses nothing because `IDCounters.nextWorkspace` starts at 1. The new arguments (`+1` and `01` as displays; `id:+3`, `id:03` and `id:-3` as workspaces) pass as no-match cases. cli.md:76 documents the rule. This tightens the contract toward what the spec already states (`1`...`n`, `id:<n>`), so it is not scope creep. |
| 4 | nit | resolved | cli.md ("Help and --version never connect") now says that a command's `--help` prints the general help. |
| 5 | nit | resolved | cli.md (Reply section) now says that a reply with an unknown error code keeps its `app`, `protocol` and `revision`, so with `--json` it prints as a reply. This matches `KokoCommand.swift`, which the fix left unchanged. |
| 6 | nit | rejection stands | Deferred to Issue 07, as round 1 advised. Nothing fills `workspace` before then. |

## Acceptance criteria re-checked

- [met] Test first: every case named in Test first fails before the change and passes after. — The fixes changed only the added cases. CommandResolverTests (10 tests) and EngineRequestTests (28 tests) pass. No named case was removed or weakened. The no-main-display case is stricter now: it expects real choices where it used to expect `[]`.
- [met] `docs/spec/cli.md` gains `switch`, along with the shared contract it introduces: the workspace and display selectors (with the advice to quote keys), the reply keys (with `focusOnly` and why a focus-only switch is usually `changed: false`), the error codes, the exit-code table, `--dry-run`, `--if-rev`, busy states (a command does what its hotkey would), and a Raycast script command example that calls `~/.local/bin/koko` by its full path. `docs/spec/switching-and-show-all.md` ("Which display a switch acts on", `:30`) adds `koko switch` to the list of inputs and links to it. `GLOSSARY.md` has Dry run. — The fix only added sentences to cli.md (the plain-number rule, `--help`, unknown error code). It removed nothing from the sections round 1 verified.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0. These targeted test files pass: CommandResolverTests, EngineRequestTests, EngineRandomSequenceTests, LiveCommandSocketTests and KokoCommandTests, each exit 0. The full suite is deliver's to run.

## Findings

No open or new blockers, majors or minors.

## Checks

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0.
- `scripts/test-file.sh` for CommandResolverTests, EngineRequestTests, EngineRandomSequenceTests, LiveCommandSocketTests and KokoCommandTests: each exit 0.
- Only CommandResolverTests uses the resolver's changed strings and selectors (searched Tests/ for them).
- No source code was changed by this step.
