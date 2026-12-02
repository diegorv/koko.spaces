VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
| --- | --- | --- | --- |
| 1 | blocker | resolved | `zones-01-fiddling-with-the-split.scenario.ts:264-274`: the step now uses `driver: "cli"` and runs `koko.switchTo(4, desk.MB.key)`, which is `koko switch 4 --display <MB>` (`e2e/src/drivers/koko.ts:341`). It throws when the reply is not ok, and ⌃⌥⌘B on the MacBook (:296) still brings Ai back, since the MacBook's previous workspace is Ai. The "only-ai" text (:514) and the pinned `why` (`scenario-list.test.ts:212`) are updated. The step's own c4 problem text and the check's `expect` still say ⌃⌥⌘4; see new finding 1. Not run live (owner-run). |
| 2 | minor | resolved | `send-and-hotkeys.md:15` (table row) and `:72`, and `switching-and-show-all.md:86`, now give the ADR-0017 exception. |
| 3 | minor | resolved | `KokoCommandHelp.swift:579-581` names the bar pill and ⌃⌥⌘ with a digit and says "koko switch never reads it". `KokoCommandHelpTests.swift:133-134` pins both phrases. That test file passed at this tree (relay record). |
| 4 | minor (owner-only) | resolved | The `kh.ts:246` comment now says the canary moves the pointer and that no step may depend on where the pointer was before an arm. The live confirmation is owner-only. |
| 5 | nit | resolved | The `_Avoid_` line under "Own display" is removed from `GLOSSARY.md`. |
| 6 | nit | resolved | `manual-checks.md:811` reads "with workspace 3 hidden (it has been since step 3)". |
| 7 | nit | resolved | ADR-0017 :33 reads "the new-workspace hotkey". |

## Acceptance criteria re-checked

- [met] Discovery checks whether e2e scenario displays-01 expects a no-display switch to open a hidden workspace on the focused display; if it does, the scenario follows the new rule. — displays-01 is unchanged since round 1, where this was met. The same old-rule assumption in zones-01 (previous finding 1) is now fixed with `koko switch 4 --display <MB>`.
- [met] The specs, the koko skill and manual check 24 describe the new rule; the bar-bridge `display=` follow-up is removed. — The stale lines from previous finding 2 (`send-and-hotkeys.md:15, :72`, `switching-and-show-all.md:86`) are fixed. `koko prefer --help` agrees with them, and check 24 step 7 is corrected.
- [met] The typecheck (`swift build --build-tests && scripts/lint.sh`) and the full suite pass. — I ran `swift build --build-tests && scripts/lint.sh` and it exited 0. The targeted tests pass (see Tests). The full suite is the ship driver's to run.

## Findings

1. **minor** — `e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts:278` and `:304`. The step now switches with `koko switch 4 --display <MB>`, but its problem message still says "the MacBook does not show Web 3 s after ⌃⌥⌘4", and check c4's `expect` still says "after ⌃⌥⌘4 the laptop shows Web …". A failing run would report the wrong action. Fix: write "after koko switch 4 --display MB" (or "after the switch") in both strings.

## Tests

- I cited 2 test files from relay records and ran none myself:
  - `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandHelpTests.swift` passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandHelpTests.swift`.
  - `e2e/src/scenarios-test/scenario-list.test.ts` passed at this tree, relay record: `bun test src/scenarios-test/scenario-list.test.ts` (cwd e2e).
- I ran the typecheck, `swift build --build-tests && scripts/lint.sh`: exit 0.
- I ran the e2e typecheck, `bun run typecheck` in e2e: exit 0.
- The runner stopped no command at its bound (no exit 124).
- Not run: the live zones-01 scenario, the live arm canary and manual check 24. All three are owner-run.
- Scope: the fixes touch only the files the previous findings named, plus the pinned test. No test was weakened or removed.

## Resolution

- Finding 1 (minor): fixed. Both strings in `e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts` (the c4 problem message and check c4's `expect`) now say "koko switch 4 --display MB" instead of "⌃⌥⌘4".
