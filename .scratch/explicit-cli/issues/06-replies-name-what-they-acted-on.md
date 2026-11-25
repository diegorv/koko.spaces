# 06: Every reply names what it acted on

**What to build:** See `../spec.md`, defaults 7 and 8 (taken by Claude while the owner slept, 2026-11-24). A mutation reply today carries `display` (the display acted on) and `workspace` only for a workspace a command created (`CommandResolution.workspace`, `.added`). It never says which workspace `template`/`variant*`/`save`/`seat`/`unseat`/`delete`/`switch` acted on, which window `send`/`zone`/`focus` acted on (with `--window front` that is the point), or which variant `variant*`/`seat`/`unseat` changed. From now on every mutation reply carries an `acted` object naming them, and `send` says in `messages` when the window moved to another display.

**Blocked by:** 05

**Status:** resolved

- [x] `CommandReply`'s mutation JSON gains `"acted": {"workspace": {"id": <n>, "number": <n|null>, "name": "<name>"}, "window": {"key": <n>, "app": "<bundle id>"}, "variant": {"number": <n>, "name": "<name>"}}`, each key present only when it applies, `{}` when none does, sorted keys like the rest of the reply; decoded and encoded (CommandReplyTests round trip). The existing `workspace` (created) field is unchanged.
- [x] Filled per command, from the state the resolver read (dry run included), with a test each in CommandResolverTests or EngineRequestTests:
  - `switch`, `move-workspace`, `swap`, `rename`, `delete`, `new`: `workspace` (the one named, or created).
  - `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `save`, `seat`, `unseat`: `workspace` (the one the named display shows) and, for the variant commands and `seat`/`unseat`, `variant` (the one changed; for `variant-add` the new one).
  - `send`, `zone`, `focus`: `window` (the key and bundle id, resolved for `--window front`), and `workspace` (`send`: the target; `zone`: the window's).
  - `show-all`, `focus-display`, rule commands: `{}`.
- [x] `koko send` of a window to a workspace shown on another display adds a message `"window <key> (<app>) moved to <display name>"` (real run and dry run; EngineRequestTests).
- [x] Help: one paragraph describing `acted`; `docs/spec/cli.md` reply section and each command's reply line; `docs/spec/koko-state.md` if it describes replies; `skills/koko/SKILL.md` (read `acted` to confirm the target; the worked example).
- [x] e2e driver (`e2e/src/drivers/koko.ts`): the reply reader accepts `acted` (a typed `obj(...)` read), and one driver test reads it.
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- `CommandResolution` (Sources/KokoCore/Command/CommandResolver.swift) gains an `acted` value; `koko new`'s `refine` in `Engine+ReadModel.swift` shows how to fill what is known only after the events (the created workspace and variant).

## Comments

- 2026-11-25, branch `issue/06-replies-name-what-they-acted-on`: mutation replies carry an `acted` object (workspace, window, variant) filled by the resolvers, dry run included; `send` to a workspace on another display adds a "moved to <display>" message; help, cli.md, the koko skill and the e2e driver read `acted`. Fix round after review 1: `acted` in move-workspace's reply bullets, help wording "Every mutation's reply has acted:", skill example placeholders. Tests: full suite passed at acd38a4 (swift test 409 + 1185 tests passed; e2e bun test 304 pass, 1 skip, 0 fail; typecheck passed). Reviews: round 1 APPROVED, round 2 APPROVED (one nit left: a 126-character help line in KokoCommand.swift:200, shipped as is).
