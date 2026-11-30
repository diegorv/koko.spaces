VERDICT: CHANGES_REQUESTED

Review of `git diff main...HEAD` (624a8f50..f36b4fac) on branch issue/03-renaming-a-display-carries-its-preferences-and-saved-arrangements.

## Acceptance criteria

- [met] Test first: in `home`, renaming `Alienware` to `Mesa` makes the AW2724HF `Mesa`, turns the preference `2 → Alienware` into `2 → Mesa`, and re-keys `Alienware,built-in` to `Mesa,built-in`, whose shown map names `Mesa`. — `SavedArrangementTests."renaming a slot renames the display, its preference and its saved arrangement, in that profile only"` (Tests/KokoCoreTests/SavedArrangementTests.swift:394) checks `state.slots[aw.id] == "Mesa"` (the `aw` fixture is the AW2724HF), `preferredSlots == [2: "Mesa"]`, `savedArrangements["home"] == ["Mesa,built-in": renamed]` with `shown`/`displays` keyed `Mesa`, and that an apply finds it. The build report says the test was seen red before the handler change; I did not re-run it red, but the handler is the only code that re-keys, so it cannot pass without it. Ran it: SavedArrangementTests 19/19, exit 0.
- [met] Test first: another profile's rule, preferences and saved arrangements with `Alienware` stay as they were. — Same test: `state.displayProfiles[1] == office` and `state.savedArrangements["office"] == officeSaved`; `ProfileChangeTests."renaming a slot rule renames its preferences in that profile only, and keeps its match"` checks `casa` (rule and `2: "externo 01"` preference) unchanged. ProfileChangeTests 8/8, exit 0.
- [met] Test first: each refusal above, with its message. — ProfileChangeTests: blank (`a slot name cannot be blank`), `Built-in` and `unclassified` (`... is a slot name koko keeps for itself`), another rule's slot compared without case (` MESA ` → `trabalho has a rule for MESA; choose another name`), plus `#`; unknown profile (`no profile named escritorio`, usage, choices) and unknown slot (`trabalho has no rule for externo 09`, usage, choices). CommandParserTests covers the CLI side (blank, `Unclassified`, missing operand). CommandParserTests 47/47, exit 0.
- [met] The CLI command round-trips through the Engine and both files; docs and the skill updated. — `EngineArrangementTests."koko display-rule rename writes the new slot to settings.json and its saved arrangement to state.json"` drives `display-rule rename` through the parser and Engine and reads back state.json (re-keyed `Mesa,built-in`) and settings.json (rule and `2: "Mesa"`); CommandRequestTests encodes and decodes `display-rule-rename`. EngineArrangementTests 16/16, CommandRequestTests 19/19, exit 0. Docs: docs/spec/cli.md (table row and section), docs/spec/displays.md, GLOSSARY.md, KokoCommandHelp page, skills/koko/SKILL.md all name the command.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exit 0 at HEAD (run by me). The targeted test files of the changed code all pass (list below); the full suite is the ship driver's to run before delivery.

## Findings

1. **major** — Sources/KokoCore/Displays/SavedArrangement.swift:44-56 (`renamingSlot`, `uniquingKeysWith: { first, _ in first }`), and its doc comment's "Two cannot collide". A rename can collide with a stale saved arrangement, and which one survives is random. `koko display-rule remove` leaves the removed slot's saved arrangements in the state (only `koko profile remove` deletes any, WorkspaceState+Handle.swift:144-149; docs/spec/displays.md:39). Failure: `home` has rules `Mesa` and `Alienware`, with saved `Mesa,built-in` and `Alienware,built-in`. The owner runs `display-rule remove home Mesa`, then `display-rule rename home Alienware Mesa`. The rename is allowed, since no other rule is named Mesa. Both arrangements re-key to `Mesa,built-in`, and Dictionary iteration order, seeded per process, picks the survivor. A temporary probe (deleted afterwards) called `renamingSlot("Alienware", to: "Mesa", in: ["Mesa,built-in": stale, "Alienware,built-in": mine])` three times: the survivor was `renamed`, then `stale`, then `stale`. So the owner's Alienware desk is silently replaced by an old LG desk about two runs in three, which breaks the decision that "a rename loses nothing". Fix: when keys collide, keep the arrangement whose combination held the renamed slot over the untouched one. Correct the doc comment, and add a SavedArrangementTests case for remove-then-rename-onto-the-removed-name.
2. **minor** — Sources/KokoCore/Displays/SavedArrangement.swift:51-54. `slotNameProblem` (ProfileChange.swift:28-36) allows commas, but `renamingSlot` splits every combination of the profile on `,`, renames the pieces and sorts them again. So any rename rewrites the key of every combination that holds a slot with a comma, even when that slot is not the one renamed. Failure (same probe): `renamingSlot("Left, Dell", to: "Mesa", in: ["Left, Dell,built-in": a])` returns the key `" Dell,Left,built-in"`. The renamed slot is not found, and the key now matches no connected combination, so the arrangement is never applied again. Renaming an unrelated slot in that profile mangles it the same way. Fix: leave a combination unchanged when none of its pieces is renamed. Then either build the new key from the arrangement's own slot keys (`displays`/`shown`) instead of splitting, or refuse `,` in a new slot name (`slotNameProblem`, with a test).
3. **nit** — docs/spec/displays.md:45 and :107. The new evidence names are added inside the caveat sentences: "Real monitors were not checked by hand, `SavedArrangementTests."renaming..."`" and "...(`DisplayChangeKeepsWorkspacesTests`, ...), `ProfileChangeTests."renaming..."`; three displays not tested". That makes it read as if those tests were the hand-check caveat. Move them into the evidence list, before the caveats.

## Checks run

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- Test files I ran at HEAD, each exit 0: SavedArrangementTests (19), ProfileChangeTests (8), CommandParserTests (47), CommandRequestTests (19), EngineArrangementTests (16), KokoCommandHelpTests (12). Six files ran.
- Test files cited from relay records, seven of them. Each passed at this tree, relay record:
  - `scripts/test-file.sh Tests/KokoCoreTests/CommandResolverTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/MonitorPreferenceTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/ProfileChoiceTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/CommandLogLineTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/DisplaySlotTests.swift`
- The test verdict rests on those 13 files.
- Probe: a temporary `Tests/KokoCoreTests/RenameCollisionProbeTests.swift`, run three times (exit 0 each) and then deleted. The worktree was clean afterwards. It is the evidence for findings 1 and 2.
- The runner stopped no command at its bound (no exit 124).
- The e2e lane was not run. The diff touches no e2e file, and no e2e test names `display-rule`.

## Notes (not findings)

- The core treats any change of a slot in place, in a profile with the same rule count, as a rename (WorkspaceState+Handle.swift:150-163). Today only `renameRule` produces such a change, and the Issue asked for this diff approach ("follow how `koko profile remove`..."). A future change that reorders rules would be read as chained renames and could merge combinations (`[A,B]` → `[B,A]` maps `A,built-in` and `B,built-in` both to `A,built-in`). Worth remembering for Issue 06.
- CommandLogLineTests does not cover any profile or display-rule log line, the new `display-rule-rename` one included. The gap was there before this branch.
- Owner-only: a live rename on the real app followed by a replug was not tried.

## Resolution

Round 1, all three findings fixed.

1. major (collision) - fixed in 33e62b07. `renamingSlot` now keeps every untouched combination as it is and writes the re-keyed ones last, so on a collision the arrangement whose combination held the renamed slot wins, whatever the dictionary order. The doc comment no longer says two cannot collide. Tests: `SavedArrangementTests."renaming onto the name of a removed rule keeps the renamed slot's saved arrangement, not the stale one"` (remove `Mesa`, then rename `Alienware` to `Mesa`, through the resolver and the handler) and `"a collision is resolved for the renamed combination whatever the dictionary order"` (30 colliding pairs, so a wrong survivor is near certain). Both failed on the old code and pass now.
2. minor (comma) - fixed in 33e62b07, by building the new key from the arrangement's own slot keys (`displays`, which hold each piece unsplit) and leaving a combination with no renamed piece unchanged. When `displays` does not join to the stored key (an arrangement edited by hand), the old split on ',' is the fallback. `slotNameProblem` still allows commas. Test: `"a slot name with a comma keeps its combination's key, whichever slot is renamed"` (an unrelated rename leaves `Left, Dell,built-in` equal; renaming `Left, Dell` gives `Mesa,built-in`). Failed on the old code, passes now.
3. nit (docs) - fixed in 23520ffd. In docs/spec/displays.md the rename tests moved into the evidence lists, before `Real monitors were not checked by hand.` and before `three displays not tested.`; the three new tests are listed, and the rename paragraph says the renamed arrangement replaces a stale one of a removed rule.
