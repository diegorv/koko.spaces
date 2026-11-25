# Issue 05 discovery: names of digits only are refused

## Files that change

- `Sources/KokoCore/Command/CommandParser.swift`: `parseRename` (:256-259), `parseNew` (:316-319), `parseVariantAdd` (:486-487), `parseVariantRename` (:513-514). After each blank check, a name of ASCII digits only once trimmed (`.whitespacesAndNewlines`, the core's trim) is `.usage(problem: "a workspace name cannot be only digits: <trimmed>")` (`variant` for the two variant commands). A private helper next to `isBlank` (:596). It runs before the `--display` check, as the blank check does; the parser runs before any connection, so `--dry-run` is covered.
- `Sources/KokoCore/ReadModel/KokoCommand.swift` help: rename (:124-127), new (:137-143), variant-add/variant-rename (:158-169, "A variant named with digits only is reached by its number" becomes the refusal).
- `docs/spec/cli.md`: rename (:303), new section, variant-add / variant-rename section (near :466), selectors (:608, :418, :466), plus the out-of-scope note (Settings window, build panel, `settings.json` not checked; `id:<n>` / the variant number still reach such a name).
- `skills/koko/SKILL.md:18`: `id:<n>` selector rule.
- `Tests/KokoCoreTests/CommandParserTests.swift`: one parameterized test.
- Issue file `## Comments`: the template note.

## Plan

1. Red: parameterized test in `CommandParserTests` over the four commands x names `"3"`, `" 12 "` (refused, with and without `--dry-run`, via `expectUsage`: exit 2, no ask) and `"3a"`, `"Room 3"` (accepted: `.socket`). See it fail.
2. Green: the parser helper and the four checks.
3. Help, `docs/spec/cli.md`, SKILL.md; Issue comment on templates.
4. Targeted checks: `swift build --build-tests && scripts/lint.sh`; `CommandParserTests`, `KokoCommandTests` (help assertions).

## Prior art

- `CommandParserTests."rename needs a name that is not blank"` and `expectUsage` (:220): the usage-error shape (exit 2, `koko: <problem>`, `didAsk == false`).
- `displayScoped` x `[false, true]` (:919): a parameterized test over commands and `--dry-run`.

## Templates (criterion 2)

`CommandResolver.resolveTemplate` (:388-401) matches `name` by name only, without case; no template selector takes a number (CLI, build panel). So `save` is not changed; noted in the Issue's Comments.

## Risks

- None for e2e: the driver tests use names "Code", "Wide", "Narrow".

## Defaults taken

- The message names the trimmed name (`... only digits: 12` for `" 12 "`), as the resolver's `variant <trimmed> exists` does.
- Only the CLI parser checks; a raw socket request with a digit-only name is not refused in the app (the Issue says "set from the CLI"; the resolver backstop is for blank names only).
- "ASCII digits" as `wholeNumber` reads them (`isASCII && isNumber`); `"007"` counts as digits only (the selector `1`-`9` is one digit, but a variant number takes any digits).
