VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | major | `windows-come-and-go.md:11` still said the newcomer "takes the keyboard" | resolved | Line 11 now reads "it goes to that seat on the other display, koko focuses nothing, and the HUD says where it went", which matches line 38 and the code. |
| 2 | major | `switching-and-show-all.md:40` said the focused display changes | resolved | Line 40 now says it "changes neither the focused display nor any display's workspace". `SeatsTests` asserts `state.focusedDisplay == openedOn`. |
| 3 | minor | `windows-come-and-go.md:38` said flatly that the keyboard stays | resolved | The sentence is now conditional: koko focuses nothing, but if macOS makes the new window key, the next scan's frontmost window moves the focused display. The section marks it not hand-checked and points to the owner question, which the Issue's `## Comments` records. The `seatNewcomerAway` doc comment and the Seating bullet (`build-mode-and-templates.md:137`) are fixed too. One flat restatement is left in another bullet, see new finding 1. |
| 4 | minor | Restore, announce, then park in the ruled-switch case was untested | resolved | `SeatsTests.swift:1149-1161` now asserts the seated window's effects in order: `["restore", "com.apple.Terminal opened in Workspace 1 on <MacBook key>", "park"]`. The exact list can fail. A new spec bullet (`windows-come-and-go.md:49`) describes the case, and the test is in the section's Evidence line. |
| 5 | nit | `apply` doc comment said the desk follows both newcomers | resolved | `WorkspaceState+Observed.swift:234-242` now says the desk follows the ruled ones and the seated one goes through `seatNewcomerAway`. |

## Acceptance criteria

- [met] Core: the seated-newcomer path returns the restore into the seat zone and an `.announce("<app> opened in <workspace name> on <display name>")`, and no focus effect; `focusedDisplay` is unchanged (core tests; the Issue 18 tests that expected the focus change because the decision changed: list them in Comments). — The fixes did not touch the code path; they only changed doc comments. SeatsTests passes (42/42, exit 0) with the exact-effects and `focusedDisplay` assertions. The ruled-switch test now pins the effect order as well. The Issue's Comments still list the changed tests.
- [met] Docs: `docs/spec/windows-come-and-go.md` (A seated app's new window goes to its seat on the other display), `docs/spec/build-mode-and-templates.md` (Seating bullet). — `windows-come-and-go.md` no longer contradicts itself: line 11, line 38 and the new bullet at line 49 agree with the code. The Seating bullet at `build-mode-and-templates.md:137` says "koko focuses nothing" and gives the HUD line. `switching-and-show-all.md:40` agrees too.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. I ran the targeted files for this round, each under the relay runner and each read from its own exit status: `Tests/KokoCoreTests/SeatsTests.swift` 42/42, exit 0; `Tests/KokoCoreTests/ObservedTests.swift` 42/42, exit 0. `swift build --build-tests && scripts/lint.sh` exit 0, and lint left the worktree clean. The fixes touch no e2e file. Round 1 found `bun run typecheck` passing, and nothing since then can change it.

## Findings

1. **nit**: `docs/spec/build-mode-and-templates.md:220` (the multi-display Seats bullet) still says flatly that the newcomer goes to its seat "leaving the keyboard where it was". That is the unconditional claim finding 3 asked to drop. Line 137 and `windows-come-and-go.md:38` now hedge it. Fix: say "koko focusing nothing", as line 137 does. (`windows-come-and-go.md:169` says "without taking the keyboard". That stays true of koko's own effects, so it can stay.)

## Checks run in this review

- `swift build --build-tests && scripts/lint.sh` under the relay runner, bound 540 s: exit 0, worktree clean afterwards.
- `scripts/test-file.sh Tests/KokoCoreTests/SeatsTests.swift`, bound 300 s: exit 0, 42/42.
- `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift`, bound 300 s: exit 0, 42/42.
- The runner stopped no command at its bound (no exit 124).
- Not run: the full suite (deliver's to run), and the two-monitor hand check (owner-only; the Issue's Comments record the open owner question).
- Scope: the fixes touch only doc comments, one test assertion, the three spec files and the workflow's own records. I found no scope creep, and no test was weakened.

## Resolution

- Finding 1 (nit): fixed. `docs/spec/build-mode-and-templates.md:220` now says "koko focusing nothing" instead of "leaving the keyboard where it was", as line 137 does.
