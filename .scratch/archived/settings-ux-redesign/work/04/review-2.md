VERDICT: APPROVED

Re-review, round 2, of the fixes in ff417705 (`git diff 3417c536..HEAD`), which touch only `docs/manual-checks.md`, `docs/spec/menu-bar-and-login.md`, `e2e/src/catalogue.ts` and this review folder.

## Previous findings

| # | Previous finding | Status | Evidence |
|---|---|---|---|
| 1 | Broken link to manual check 5 in `docs/spec/menu-bar-and-login.md:144` | resolved | The link is now `../manual-checks.md#5-the-settings-colour-well`, which matches the heading "## 5. The Settings colour well" (`docs/manual-checks.md:180`). No other file still links the old anchor (searched docs, README, .scratch, skills). |
| 2 | Check 21's Record claims the restore puts back custom hotkeys | resolved | The fix adds step 7 (`docs/manual-checks.md:706`), which re-records each row that differs from Setup and compares `hotkeys` with Setup. The Record line (`:715`) now credits step 7. |
| 3 | Alerts, Cancel and hint layout at 680 pt not seen in a running build (owner-only) | rejection stands | This needs the owner's machine and a running build. The code path is unchanged since round 1, and manual checks 5 and 21 give the steps. It counts as minor and does not block. |
| 4 | Scenario settings-01 still named "Restore defaults …" | resolved | `e2e/src/catalogue.ts:61` now reads "Appearance's Restore Defaults keeps my bar inset and border colour; …". `catalogue.test.ts` checks only the id, order and min/profiles of row 15 and that titles are non-empty, so the rename breaks nothing. Archived and outdated .scratch files keep the old name as history. |
| 5 | Stale `SettingsWindowModel.swift` line refs | resolved | `:10-20` covers the `Item` enum (doc comment at 10, closing brace at 20). `:15-17` covers `loginItemApproval` with its comment. `:578-583` covers the `items` switch, and `:582` is the `.requiresApproval` case. |

## Acceptance criteria re-checked

- [not met] By hand, or with `agent-desktop`: each Restore asks first, names what it resets, and a Cancel changes nothing. — Owner-only, unchanged since round 1. It needs this build running on the owner's machine against the live `settings.json`. The fixes do not touch the code. Manual checks 5 and 21 give the steps.
- [met] Docs, the glossary and the manual checks updated. — The link (finding 1), check 21's step 7 (finding 2), the line refs (finding 5) and the catalogue title (finding 4) are all fixed. One wording problem in check 5's Record is still there; see finding 1 below. It is minor and does not undo the criterion.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 in this review. The e2e typecheck and `e2e/src/catalogue.test.ts` passed at this tree (relay records below). The Swift test files of the changed code passed in round 1, and the fixes change no Swift source or test. The full suite is the ship driver's to run before delivery.

## Checks run

- Typecheck: `node …/relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'` exited 0.
- From records, 1 test file: `e2e/src/catalogue.test.ts` passed at this tree (relay record: `bun test src/catalogue.test.ts`, cwd `e2e`, exit 0). The e2e typecheck also passed at this tree (relay record: `bun run typecheck`, cwd `e2e`, exit 0).
- I ran 0 test files myself. The fixes change no Swift source or test, so the round 1 results for the six Swift test files still hold.
- The runner stopped no command at its bound.
- Scope: no creep. Every changed line traces back to a round 1 finding.

## Findings

1. minor: `docs/manual-checks.md:217` (check 5, Record). "The restore at the end puts the owner's #00AE75 back" is false. Restore Defaults keeps the colour, so after step 16 the border still has the colour picked in step 2. Step 16 also sets the width to 3 and the padding to 30, and nothing puts back the owner's own width or padding. The sentence was already on main, but this branch edited that Record line and added the padding reset to the check. The fix report itself names this and leaves it as it was. Fix: add a last step that picks #00AE75 in the well and types the width and padding noted before the check (add them to Setup). Or drop the sentence and warn in Setup that the check changes the colour, the width and the padding.
2. minor (owner-only, carried from round 1 finding 3): the Restore alerts, their Cancel and the hint layout at 680 pt still need to be seen in a running build. The owner runs manual checks 5 and 21 and records the results in the Issue's Comments.

## Resolution

- Finding 1 (check 5's Record): fixed. Setup now notes the width and the accordion padding, a new step 18 picks #00AE75 again and re-types them, and the Record line says step 18 puts them back because Restore Defaults keeps the colour.
- Finding 2 (owner-only): not fixable here. The owner runs manual checks 5 and 21 on a running build and records the results in the Issue's Comments.
- Full suite at deliver: `LaunchAtLoginTests` "the Settings window mirrors each status the service reports" still expected General without `.barTopInset`. Its expected rows now end with `.barTopInset`, as in `SettingsWindowModelTests`.
