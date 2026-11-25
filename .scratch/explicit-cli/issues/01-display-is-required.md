# 01: --display is required on every display-scoped command

**What to build:** See `../spec.md`, default 1 (taken by Claude while the owner slept, 2026-11-24). Today `switch`, `new`, `delete`, `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `save`, `seat` and `unseat` act on the focused display when `--display` is left out (`CommandResolver.display(_:in:)` reads a nil selector as `"focused"`). The focused display is inferred (last activated window, last click, last switch, opening the status menu) and `--if-rev` does not guard it. From now on the CLI names it: `--display` is required, as on `move-workspace` and `swap`, and `--display focused` is the explicit way to ask for the focused display. Hotkeys, the menu and `koko://` URLs are unchanged.

**Blocked by:** none

**Status:** ready-for-agent

- [ ] Each of `switch`, `new`, `delete`, `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `save`, `seat`, `unseat` without `--display` is a usage error (exit 2) `<command> needs --display`, printed before any connection to the app, also with `--dry-run` (CommandParserTests, one parameterized test).
- [ ] With `--display` each parses as today; `--display focused`, `main`, an ordinal and a key all still resolve (existing resolver tests keep passing; one parser test per selector kind on `switch`).
- [ ] `--help` for each command still works without `--display`.
- [ ] The help (`KokoCommand.help`): each usage line shows `--display <display>` as required (no brackets), and the paragraphs say "--display is required; focused names the display a hotkey acts on" instead of "(the default: …)". `KokoCommandTests` updated.
- [ ] Every caller that omitted `--display` passes it: `e2e/src` (the driver already scopes these, check `displayScoped` and its tests), `scripts/`, `docs/spec/*.md` examples, `skills/koko/SKILL.md` (commands list, rules, worked example), the Raycast examples in `docs/spec/cli.md`.
- [ ] `docs/spec/cli.md`: each command's section, the `--display` bullet, the command table; a line in the CLI spec's decisions that this replaces the "defaults to the focused display" rule (cite this Issue).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Line numbers are from main at 45fe923; workspace-move-swap Issue 01 lands first and moves them (it adds `koko swap`). Find code by name: `CommandParser.parseSwitch`, `parseNew`, `parseDelete`, `parseTemplate`, `parseVariant`, `parseSave`, `parseVariantAdd`, `parseVariantRename`, `parseVariantDelete`, `parseSeat`, `parseUnseat`, and `parseMoveWorkspace` as the model (`guard let display = flags.values["--display"] else { return .usage(problem: "move-workspace needs --display") }`).
- Keep `CommandRequest`'s `display: String?` fields and the resolver's nil handling as they are (the Engine and tests build requests directly); only the parser requires the flag. Say so in the parser's doc comments.
- `send`, `zone`, `focus`, `rename`, `show-all` and the rule commands take no `--display` and are not changed here (`helpOrDisplay` keeps refusing `--display` on `send`/`zone`).
- No compatibility (owner, 2026-11-22): scripts without `--display` break; that is the point.

## Comments
