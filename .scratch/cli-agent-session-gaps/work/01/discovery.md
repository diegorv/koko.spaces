# Issue 01 discovery

Text only. Each proposed sentence was checked against the code below before writing.

## Files that change

- `skills/koko/SKILL.md`: `:18` workspace bullet (wrong claim), `:19` zone bullet (`windows[].zone`), `:22` display bullet (items 1, 3), Commands `:45` renumber (item 9), `:52` prefer (item 4), Rules near `:64` move-workspace (item 6), new Rules lines for accordion (2), parked (5), log (7), a "When the screen differs" section (8) and an "Arranging a workspace" recipe.
- `Sources/KokoCore/ReadModel/KokoCommandHelp.swift`: `state` page `:87` (items 1, 5); every display-selector paragraph (`:119`, `:139`, `:160`, `:175`, `:225`, `:303`, `:530`) gets "1-n in the order of koko state's displays (main first)" (item 3); `move-workspace` `:143` (item 6); `renumber` `:210` (item 9); `prefer` `:530` (item 4); protocol exit 69 `:595` adds the socket path (`path_too_long`).
- `docs/spec/cli.md`: `:669` ordinal = `koko state`'s `displays` order; `:809` skill summary lists the new topics.
- `Tests/KokoCoreTests/KokoCommandHelpTests.swift`: new expected substrings (test-first).

## Facts checked

- `activeWorkspace` is `desk.shown[...]?.rawValue`, the workspace id (`ReadModel.swift:282`); window `zone` is a zone id (`:302`).
- Ordinals count `displaysInReadingOrder` (`CommandResolver.swift:981`), the same order `koko state` lists `displays` (`ReadModel.swift:279`, `WorkspaceState.swift:96`).
- Names resolve case-insensitively (`CommandResolver.swift:1013`); a one-digit selector is always a number (`:1008`).
- Renumber: a default name follows its number for both workspaces, a given name is kept (`WorkspaceState+Reorder.swift:57-74`).
- Accordion: built-in templates carry none (`BuiltInTemplates.swift`); `applyTemplate` copies a template's accordions (`WorkspaceState+BuildMode.swift:104`); `koko templates` and `variants[].zones[]` print `accordion`.
- Send into a hidden workspace that seats the app takes the seat zone; the next switch restores it there (`WorkspaceState+Send.swift:122-149`).
- Log: subsystem `dev.diegorv.koko-spaces`, category `events` (`EventLogLine.swift:12`); "effect not carried out" is category `effects` (`EffectDispatcher.swift:269`).
- `path_too_long` exits 69 from the client (`CommandTransportResult.swift:20`, `KokoCommand.swift:76`), not a `CommandErrorCode` case, like `not_running`. SKILL.md and cli.md already list it; only the help's protocol page lacks it.

## Plan

1. Add help-test expectations, see them fail, edit `KokoCommandHelp.swift`, run `KokoCommandHelpTests`.
2. Edit SKILL.md and cli.md.
3. Typecheck + lint, `KokoCommandHelpTests`, `KokoCommandTests` (prints the help).

## Defaults taken

- Item 2 has no help page (no accordion command); item 7, 8 and the recipe have none either: SKILL.md only.
- Item 5 adds show all (nothing is parked, invariant 5) and left alone (never parked nor restored) to the rule.
- Item 9: the other workspace is renamed only when its name is also a default (the code), not always.
