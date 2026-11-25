# 05: Names of digits only are refused

**What to build:** See `../spec.md`, default 6 (taken by Claude while the owner slept, 2026-11-24). A workspace named "3" or a variant named "2" is shadowed by the number selector: `koko switch 3` reaches workspace number 3, never the one named "3", and destructive commands (`delete`, `variant-delete`) take the number. From now on a name made only of digits (after the core's trim) is refused when it is set from the CLI.

**Blocked by:** 04

**Status:** resolved

- [x] `koko rename <ws> <name>`, `koko new --name <name>`, `koko variant-add <name>` and `koko variant-rename <v> <name>` with a name of ASCII digits only (after trimming whitespace, e.g. "3", " 12 ") are usage errors (exit 2) `a <workspace|variant> name cannot be only digits: <name>`, before any connection, also with `--dry-run` (CommandParserTests, one parameterized test). Names with a digit and anything else ("3a", "Room 3") are accepted.
- [x] `koko save <name>` (template names) is checked too if a template is ever selected by number; if not, note in Comments that templates are selected by name only and are not changed.
- [x] Help and `docs/spec/cli.md` (`rename`, `new`, `variant-add`, `variant-rename`) state the rule; `skills/koko/SKILL.md`'s selector rule ("`id:<n>` is the only way to reach … an all-digit name") is updated: such names can no longer be made from the CLI.
- [x] Note in `docs/spec/cli.md` that names set in the Settings window, the build panel or `settings.json` are not checked by this Issue (out of scope), so `id:<n>` stays the way to reach one.
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Comments

- Templates are selected by name only: `CommandResolver.resolveTemplate` matches the trimmed name without case, and no CLI command or panel takes a template number. So `koko save` is not changed; a template named "3" is reached by `koko template 3`. Stated in `docs/spec/cli.md`, "Names of digits only".
- 2026-11-25, branch `issue/05-digit-only-names-are-refused`: `rename`, `new --name`, `variant-add` and `variant-rename` refuse a name of digits only (usage error, exit 2, before any connection); help, `docs/spec/cli.md` and `skills/koko/SKILL.md` state the rule. Full suite at cb4c44f passed: swift test 1175 tests in 81 suites; e2e bun test 303 pass, 1 skip, 0 fail; typecheck passed. Reviews: round 1 APPROVED (two doc findings fixed), round 2 APPROVED (one optional wording nit).
