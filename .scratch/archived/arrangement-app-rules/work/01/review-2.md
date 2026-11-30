VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: check 18's Setup does not rule out an existing Spotify `switch` rule | resolved | `docs/manual-checks.md:607` now says: if `koko rules` lists Spotify with `switch`, run `koko rule-set com.spotify.client 5` without `--switch` first, and step 5 restores it. Step 5 restores every noted rule "with `--switch` where noted", so the owner's switch comes back. |
| 2 | minor: the restore test does not check that the revision stays put | resolved | `Tests/KokoPlatformTests/EngineArrangementTests.swift:500` reads the revision through `engine.read` after `setAppRule` and its write, and line 505 expects `restored?.revision == revision`. `Engine.read` (`Engine.swift:298`) hands back the same `self.revision` the reply carries, so a rules-only save that moved the revision would fail this. The other assertions in the test are unchanged. |

## Acceptance criteria re-checked

- [met] Test first: `--dry-run`, no active profile, an empty desk and a stale `--if-rev 0:0` leave the rules and the file untouched. After `setAppRule` changes a rule, a save on the frozen clock replies `changed: true` and restores the desk's rules; a third save replies `changed: false` and writes nothing. — The restore test still checks `changed: true`, the restored rules, exactly one `[.appRules]` write, and a third save with `changed: false` and no write. It now also pins the revision. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift` (exit 0).
- [met] By hand, a new check 18 in `docs/manual-checks.md`, after check 17. Setup: note `koko rules`; Spotify alone in workspace 5, which is hidden; Chrome with windows in two workspaces. Steps: Replace Saved Arrangement and read the two-line HUD. Settings › Apps has a Spotify row with workspace 5 and the switch off, and no Chrome row. Quit Spotify, keep workspace 5 hidden, open Spotify. Expected: the HUD says `Spotify opened in <workspace 5 name> (hidden)`, no Spotify window is visible, and ⌃⌥⌘5 shows it. Close: restore the noted rules with `koko rule-set`. — Check 18 (`docs/manual-checks.md:601-627`) keeps its Setup, steps, expected results and restore step, and its Setup now rules out a Spotify `switch` rule before the save. Running it needs the owner at the Mac.

## Checks

- Typecheck: `swift build --build-tests && scripts/lint.sh` ran under `relay timeout 540` and exited 0.
- Test files cited from relay records: 1 (`Tests/KokoPlatformTests/EngineArrangementTests.swift`, the only test file the fixes change). Test files I ran: 0.
- No command hit its bound (no exit 124).
- Scope: the fix commit `c7a464b2` touches only the restore test (two lines), check 18's Setup (one sentence) and the review's Resolution. It weakens and deletes no test.
- Not probed: I did not run a mutation to show that the revision assertion fails when a rules-only save moves the revision. I read it as able to fail because both sides come from the Engine's `revision`.

## Findings

None open, none new.
