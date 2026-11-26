VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | `focusWindow` (`e2e/scenarios/fixtures.ts:593-609`) now calls `handOver` for a window already in front: `koko focus-display <side>`, a wait of up to 1 s for another window to come in front, then `kh.focus(id)` again. The trace holds against the source. `switchDesk` to the shown workspace returns no focus effect (`WorkspaceState+Switch.swift:49`), and `focusEffect(on:)` (`:366-372`) focuses `lastFocused` or the lowest-keyed shown member and sets it, so the second raise is an activation that names `id`. When koko's own target is `id`, nothing is raised, `lastFocused` is already `id`, and the raise is skipped. Mutation check: replacing `if (raised.ok) await kh.focus(id);` with a no-op fails the unit test in `fixtures.test.ts` (11 pass, 1 fail); the file was restored afterwards. The doc comment now matches the code. |
| 2 | major | resolved | `fakes.ts` keeps `lastFocused` per workspace. It is set on a landed activation (`:208-216`), on a new window opening (`:275`), and on `focus-display` or a switch that changes the shown workspace (`focusEffect`, `:284-292`, `:401-416`). `send --window` clears the source's entry only (`:385-386`). `posts` records `for <windowID or none>` (`:195-197`). The step-5 test and the step-16-shaped unit test assert that ⌃⌥⌘F2 acts on the sent window. |
| 3 | minor | resolved | `kh.focus` of a window not in front lands its effects 15 ms later (`landings`, `:208-216`), applied by `activate()` on `state()` and `focused()`. The guard's "only then" half now depends on that delay. The fix report says removing `inFront &&` fails 2 tests; I did not re-run that mutation. |
| 4 | nit | rejection stands | The Issue file belongs to the main session. The Issue still has no `- [ ]` checklist, so deliver should note it. |

## Acceptance criteria

The Issue has no `- [ ]` checklist, so this review has no criterion lines. Judged against the Issue's instructions: the classification as drift stands, and the fix gives day-01 step 5 a path that works in the fake. The live check on the two-display desk is the owner's.

## Findings

1. **minor**, `e2e/src/scenarios-test/fixtures.test.ts:207-221`. When the second raise in `handOver` is removed, the step-5 test still passes: on the fake desk, VS Code is the window `focusEffect` picks on Dev, so the second raise is never exercised there. Only the unit test at `:141-165` covers the second raise. This is enough for this Issue, so no change is needed. A future change to the fake's Dev seeding could leave the step-5 shape covered only by the unit test.
2. **minor**, owner-only: no one has run the live day-01 steps 5–24 on the two-display desk. The 1 s wait for macOS to raise koko's focus target has not been measured live. The fix report's risk applies: a late raise makes `postKey` fail visibly rather than act on the wrong window.
3. **nit**, `.scratch/real-e2e/issues/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md`. `relay review-lint` on this file fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md` (exit 1), because the Issue has no `- [ ]` checklist. **Fix:** deliver should note it; the main session owns the Issue file.

## Checks run in this review

- `bun test src/scenarios-test/fixtures.test.ts src/scenarios-test/scenario-list.test.ts src/safety/seed.test.ts src/safety/harness-01.test.ts src/safety/session.test.ts` (in `e2e/`): 35 pass, 0 fail, exit 0.
- `bun run typecheck` (in `e2e/`): exit 0.
- `scripts/lint.sh`: exit 0. No Swift file changed on the branch, so I did not run `swift build`.
- Mutation (reverted): without the second raise, `fixtures.test.ts` exits 1 (1 fail).
- The runner stopped no command at its bound.
- The full suite was not run; deliver runs it.

## Resolution

- Finding 1 (minor): rejected, no change. The review itself judges the coverage enough for this Issue: the unit test at `e2e/src/scenarios-test/fixtures.test.ts:141-165` fails when the second raise is removed (the reviewer's mutation check). Making the step-5 test exercise the second raise would mean changing the fake desk's Dev seeding, which this Issue does not ask for.
- Finding 2 (minor, owner-only): not fixable in deliver. The live day-01 steps 5-24 on the two-display desk and the 1 s wait for macOS to raise koko's focus target need the owner's hand run.
- not fixed (nit): `.scratch/real-e2e/issues/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md`. `relay review-lint` on this file fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md` (exit 1), because the Issue has no `- [ ]` checklist. **Fix:** deliver should note it; the main session owns the Issue file.
