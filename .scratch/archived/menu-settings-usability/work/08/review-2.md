VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | docs/spec/menu-bar-and-login.md:110 said Hotkeys shows its note "as the header of their one section" | resolved | Commit 89d801aa changes only that sentence. It now reads "Apps shows a note over its rows, as the header of its one section, and Hotkeys shows its note above its first section's title, "Workspaces" (`[Send and hotkeys](send-and-hotkeys.md)`)". That matches the view: `Sources/KokoSpaces/SettingsWindowView.swift:183-196` draws one `Section` per `hotkeySections` entry, and only the first section's header puts `note` above `Text(section.title)`. The model's first section is "Workspaces" (`SettingsWindowModelTests` checks the order). |
| 2 | nit | Issue file says "14 rows", `HotkeyRow` has 13 cases | rejection stands | The Issue file is workflow input, and the branch correctly adds no row. The Resolution records the count for deliver and the owner. |

## Acceptance criteria re-checked

- [met] `docs/spec/send-and-hotkeys.md` (and `menu-bar-and-login.md` if needed) updated. — `send-and-hotkeys.md:48` lists the four sections and their rows (unchanged since the first review). `menu-bar-and-login.md:110` now describes the Hotkeys note above the "Workspaces" title (89d801aa), which matches `SettingsWindowView.swift:183-196`.
- [not met] By hand: the page shows four sections; recording a hotkey in any of them, a refusal under its row, and an unavailable mark still work. — Owner-only: it needs the running app on the owner's Mac, live key presses and another app holding a hotkey. Not run. The fix commit touches no Swift code, so the code reading from the first review (view lines 183-217, row body unchanged, `recording`/`refusal` keyed by `HotkeyRow`) still holds.

## Findings

None open or new.

## Checks run in this review

- Fix diff (`git diff 686aab37..HEAD`): only `docs/spec/menu-bar-and-login.md` (1 line) and the review file's `## Resolution`. No source or test changed, no test weakened or deleted, no scope creep.
- `relay check-records`: one record at this tree, `scripts/lint.sh` (exit 0), which covers no test file. 0 test files cited from records, 0 test files run: the fixes add or change no test and change no code a test reaches. `SettingsWindowModelTests.swift` passed in the first review on the same Swift code.
- Typecheck and lint: `swift build --build-tests && scripts/lint.sh` under the bounded runner (bound 540 s): exit 0.
- No command was stopped by the runner at its bound.
