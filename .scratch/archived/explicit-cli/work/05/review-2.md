VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | nit, `docs/spec/cli.md` "Names of digits only" omits a raw socket request | resolved | `docs/spec/cli.md:609` now says "the app does not check the name either, so a raw socket request with a digit-only name is applied". Verified: `digitsOnlyProblem` is called only from `CommandParser.swift` (:260, :321, :490, :518); no other source in `Sources/` checks a digit-only name. `skills/koko/SKILL.md:18` lists "a raw socket request" among the ways such a name can exist. |
| 2 | nit, "one-digit name" is not exact for "0" | resolved | `skills/koko/SKILL.md:18` and `docs/spec/cli.md:620` say "one digit from 1 to 9". Verified against `CommandResolver.workspace` (CommandResolver.swift:802, `selector.count == 1, let number = Int(selector), number >= 1`): "0" falls through to the name branch. |

## Acceptance criteria

- [met] Help and `docs/spec/cli.md` (`rename`, `new`, `variant-add`, `variant-rename`) state the rule; `skills/koko/SKILL.md`'s selector rule ("`id:<n>` is the only way to reach … an all-digit name") is updated: such names can no longer be made from the CLI. — The fix commit cb4c44f changes only wording in `docs/spec/cli.md:609,620` and `skills/koko/SKILL.md:18`; the rule statements in the rename/new/variant sections and the help (KokoCommand.swift) are untouched. SKILL.md:18 still says "The CLI cannot make an all-digit name".
- [met] Note in `docs/spec/cli.md` that names set in the Settings window, the build panel or `settings.json` are not checked by this Issue (out of scope), so `id:<n>` stays the way to reach one. — `docs/spec/cli.md:609` keeps the Settings window, build-mode panel and `settings.json` note and "`id:<n>` stays the way to reach such a workspace", now with the raw socket clause added.

## Other checks

- Typecheck: `swift build --build-tests && scripts/lint.sh` under the bounded runner (540 s): exit 0.
- The fixes touch docs only (`git diff 0cbbc05..HEAD` outside `.scratch`: `docs/spec/cli.md` +2/-2, `skills/koko/SKILL.md` +1/-1); no source or test file changed, so no test file needed a re-run. No test asserts the changed wording (the help text is unchanged).
- No command was stopped by the runner at its bound (no exit 124).
- No scope creep, no weakened or deleted test.

## Findings

1. nit, `docs/spec/cli.md:609` — The sentence now reads "…is not checked, and the app does not check the name either, so a raw socket request with a digit-only name is applied. So a digit-only workspace or variant name can still exist." Two consecutive "so" clauses read awkwardly, and a raw socket request sits under "Out of scope" although it is not a UI path. Fix (optional): "…or by editing `settings.json` is not checked, nor is a raw socket request (the app does not check names), so a digit-only workspace or variant name can still exist."
