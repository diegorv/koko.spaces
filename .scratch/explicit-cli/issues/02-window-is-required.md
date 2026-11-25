# 02: --window is required on send and zone

**What to build:** See `../spec.md`, default 2 (taken by Claude while the owner slept, 2026-11-24). Today `koko send <ws>` and `koko zone <n>` without `--window` act on the "front window" of the focused display: the window koko last saw focused there, which from a terminal is the terminal itself, and the reply never names it. From now on `--window` is required. `--window <key>` works as today; `--window front` is the explicit way to ask for the front window (today's no-`--window` behavior, keyboard focus included). Hotkeys are unchanged.

**Blocked by:** 01

**Status:** resolved

- [x] `koko send <ws>` and `koko zone <n>` without `--window` are usage errors (exit 2) `<command> needs --window <key> or --window front`, before any connection, also with `--dry-run` (CommandParserTests).
- [x] `--window front` gives exactly today's no-`--window` request (`window: nil`), so the resolver, Engine and hotkey paths are unchanged (CommandParserTests; CommandRequestTests if the encoding is touched).
- [x] `--window <key>` parses as today; `--window 0`, `--window -1`, `--window abc` stay usage errors with today's message, and `front` is accepted only lowercase.
- [x] Help: usage lines `koko send <workspace> --window <key|front> …` and `koko zone <n> --window <key|front> …`; the send/zone paragraph says the window is required and what `front` means, and no longer says what happens without it. `KokoCommandTests` updated.
- [x] Every caller passes it: `e2e/src` (driver already passes keys; check `windowed` and tests), `scripts/`, `docs/spec/*.md` examples, `skills/koko/SKILL.md` (it already says "Name the window"; make the rule match: no implicit window exists any more).
- [x] `docs/spec/cli.md` (`koko send`, `koko zone`, the command table) and `docs/spec/send-and-hotkeys.md` where it describes the CLI forms.
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- `CommandParser.windowKey(_:command:)` returns `Int?` (nil without the flag). Change it to require the flag and map `"front"` to nil; keep `CommandRequest.send/zone`'s `window: Int?` as is.
- Do not touch `helpOrDisplay`.

## Comments

- 2026-11-24, branch issue/02-window-is-required: `koko send` and `koko zone` now need `--window <key>` or `--window front` (usage error, exit 2, otherwise); `front` gives the old front-window request. Help, CLI spec, skill and e2e help fixture updated. Review round 1: APPROVED with two nits, both fixed (engine test names use `--window front`, help assertion checks per-line phrases); round 2 re-review: APPROVED. Full suite at 8624b6a: exit 0 (Swift Testing 401 + 1156 passed, bun 303 pass / 1 skip / 0 fail, tsc ok).
