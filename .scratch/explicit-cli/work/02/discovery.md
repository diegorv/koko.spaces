# Issue 02 discovery: --window is required on send and zone

Same shape as `work/01` (a required flag checked in the parser, help, docs, skill); only what differs is listed.

## Files that change

- `Sources/KokoCore/Command/CommandParser.swift`: `windowKey(_:command:)` (:589) fails without `--window` with `<command> needs --window <key> or --window front`, maps exactly `front` to `.success(nil)`, keeps the key check and its message. `parseSend` (:141) and `parseZone` (:167) call it after their operand checks, as today, so `send --dry-run` still says "send needs a workspace" and `zone 0` keeps its message. Doc comments: usage lines `--window <key|front>`. `helpOrDisplay` untouched.
- `Sources/KokoCore/ReadModel/KokoCommand.swift` `help`: usage lines :21-22; the send/zone paragraph :90-100 rewritten: `--window` is required, a key or `front` (the front window of the focused display, as the hotkeys use, keyboard focus included); nothing on "without --window".
- Tests: `Tests/KokoCoreTests/CommandParserTests.swift` (:73-92 rows gain `--window front`; new parameterized test for the missing flag, with and without `--dry-run`, never asks; `Front`/`FRONT` rows in the key usage test), `Tests/KokoCoreTests/KokoCommandTests.swift` (:194-196 usage lines; a paragraph assertion).
- `e2e/src/drivers/koko.test.ts:66`: the help fixture line, to the new usage line. The driver already passes keys (`koko.ts:316-317`) and its `windowed` probe (:126, :380) matches the new line (`koko send ` and `--window`). `scripts/smoke/cli.py` already passes `--window`; no change.
- Docs: `docs/spec/cli.md` command table rows :17, :19 (`--window front`), sections `koko send` (:149-164), `koko zone` (:166-180), "What both share" (:182-190, incl. the `koko send 3` example and evidence list), "send and zone by window key" (:201 "without `--window`"), :260 ("without `--window`" becomes `--window front`). `docs/spec/send-and-hotkeys.md:110`, `:222`. `skills/koko/SKILL.md:57`.

## Plan

1. Red: parser tests for the missing flag, `front`, case. Run `CommandParserTests`, see it fail.
2. Green: `windowKey` change; update the rows that relied on no flag.
3. Help text and `KokoCommandTests`.
4. e2e fixture, docs, skill.
5. Targeted checks: typecheck + lint, `CommandParserTests`, `KokoCommandTests`, `CommandRequestTests` (not touched, encoding unchanged; run only if touched), `e2e/src/drivers/koko.test.ts`, e2e typecheck.

## Prior art

- `CommandParserTests."send and zone refuse --display"` (usage, exit 2, `!didAsk`), `expectUsage(_:problem:)`.

## Risks

- `--window -1` stays "--window needs a value" (MutationFlags reads a dash value as missing), as today.
- Engine/resolver tests and hotkeys use `CommandRequest` with `window: nil` directly; unchanged. Test names such as `EngineRequestTests."koko send 2 sends the front window …"` stay (they test the request, which `--window front` still sends).

## Defaults taken

- Missing-flag check placed after the operand checks (as `--display` in Issue 01), so existing usage messages for bad operands win.
- `front` matched exactly (lowercase); `Front` gets today's "needs a window key of 1 or more: Front".
