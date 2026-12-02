VERDICT: CHANGES_REQUESTED

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the sections are Workspaces, Windows, Layout, Displays, with the rows above. — `SettingsWindowModelTests."the hotkey rows are grouped in Workspaces, Windows, Layout and Displays"` (Tests/KokoCoreTests/SettingsWindowModelTests.swift:112-123) checks the four titles in order and each section's rows. It was committed in f36be18e before the model in aa29b934. It passes at HEAD (my run, exit 0, 59 of 59). Inside Workspaces, Show all windows comes before Previous workspace. That follows the Issue's rule that each section lists its rows "in `HotkeyRow` order" (`HotkeyRow.swift:5`: `showAll, back`), although the Issue's example list has them the other way round. The rule is the more specific instruction and the builder's discovery notes the choice.
- [met] Test first: every `HotkeyRow` case appears in exactly one section. — `SettingsWindowModelTests."every hotkey row is in exactly one section, …"` (:125-135) checks that `hotkeys` is `HotkeyRow.allCases`, that each item is in exactly one section, and that the sections hold `allCases.count` items in total. A case missing from `hotkeyGroups` gives count 0 for its item, so the test fails. My mutation put `.cycle` in Layout too: the test failed at :132 and :134, the other test failed at :116, and the file was restored from a saved copy.
- [not met] By hand: the page shows four sections; recording a hotkey in any of them, a refusal under its row, and an unavailable mark still work. — Owner-only: it needs the running app on the owner's Mac, key presses recorded live, and another app holding a hotkey to show the Unavailable mark. Not run. From reading the code: `SettingsWindowView.swift:183-217` draws one `Section` per `hotkeySections` entry. The row body (LabeledContent, the Unavailable label, `shortcutButton`, the refusal text under the row) is the old code moved unchanged into `hotkeyRows`, and `recording` and `refusal` are still keyed by `HotkeyRow`.
- [not met] `docs/spec/send-and-hotkeys.md` (and `menu-bar-and-login.md` if needed) updated. — `send-and-hotkeys.md:48` and `:58` are updated: the rows are listed by section, the note is above the first section, and the evidence gives the new ranges and tests. `docs/spec/menu-bar-and-login.md:110` was left as it was, and it still says "Hotkeys and Apps show a note over their rows, as the header of their one section". That is now false for Hotkeys, so this file did need an update (finding 1).
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests && scripts/lint.sh` under the bounded runner: exit 0. The targeted test file for the changed code, `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`, passed (exit 0, 59 tests). The full suite is the ship driver's to run once before delivery, not this step's.

## Findings

1. minor: docs/spec/menu-bar-and-login.md:110. The sentence "Hotkeys and Apps show a note over their rows, as the header of their one section, saying how the rows work" no longer describes the Hotkeys page, which now has four titled sections with the note above the first one's title. Fix: say that Apps shows its note as the header of its one section, and that Hotkeys shows its note above its first section's title, "Workspaces" (see [Send and hotkeys](../../../../../docs/spec/send-and-hotkeys.md)).
2. nit: .scratch/menu-settings-usability/issues/08-the-hotkeys-page-groups-its-rows.md:3,11. The Issue says "14 rows", but `HotkeyRow` has 13 cases and the four sections list those 13. No code change is needed: the branch adds no row, which is right. This is noted so deliver or the owner is not misled by the count.

## Checks run in this review

- `relay check-records`: "no record of this tree", so 0 test files are cited from records and 1 test file was run.
- Typecheck and lint: `swift build --build-tests && scripts/lint.sh` (bound 540 s), exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift` (bound 300 s): exit 0, 59 tests passed, including both new tests. The test verdict rests on this file only. It is the test file of the one changed source file under Tests' reach (`SettingsWindowModel.swift`). `SettingsWindowView.swift` has no tests. No test asserts a name or text the branch changed: the row titles and the note text are unchanged, and a grep of `Tests` and `e2e/src` for "one section" finds only unrelated hits.
- Mutation (`.cycle` added to Layout): exit 1, with both new tests failing as expected. The file was restored from a copy, and `git status` was clean afterwards.
- No command was stopped by the runner at its bound.
- Scope: the diff touches only the model, the view, the model's tests, the spec and the workflow's discovery record. There is no scope creep. The flat `hotkeys` list stays because existing tests read it.

## Resolution

1. Fixed (minor, docs/spec/menu-bar-and-login.md): the sentence now says Apps shows its note as the header of its one section, and Hotkeys shows its note above its first section's title, "Workspaces", linking to send-and-hotkeys.md. Commit: see `git log` entry "docs: Hotkeys note sits above its first section" on this branch.
2. No change (nit, Issue file says "14 rows"): HotkeyRow has 13 cases and the sections list all 13; the Issue file is workflow input, so the count is left for deliver and the owner, as the reviewer noted.
