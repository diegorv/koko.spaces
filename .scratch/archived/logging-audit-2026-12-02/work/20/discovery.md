# Issue 20 discovery

Docs and comments only; no code, no new test. Line numbers at b1b32487 (the Issue cites 4d1f67b2).

## Files that change

- `docs/swift.md:80-81` (SW-28): a clause naming the two public exceptions (D5, D11); the _Why_ predicate gains `--level debug` and `AND process == "KokoSpaces"`, and names `koko log` for after the fact.
- `docs/manual-checks.md:37, :63, :363, :430`: the process term in each predicate; `:63` (check 1 step 14) and `:430` (check 12 step 6) also name `koko log --category effects`.
- `docs/spec/persistence-and-recovery.md` Event log (`:242`, `:262`, `:265`):
  - both predicates in `:242` gain the process term, with why (tests log under the same subsystem);
  - "one of two levels" also names the drag's `.error` line (`DragLines.swift:113`, logged by the Engine in `events`, `Engine.swift:649`);
  - the successful reads at `.debug` gain `profiles`, `displayRules`, `arrangements`, `arrangementShow` (`CommandLogLine.swift:80`);
  - "about 16 hours" becomes about 8 to 10 h, linked to `validate-05-06-20.md:13`;
  - `:262`: the `.debug` `pointer moved to <x>, <y>` line in category `effects`, unified log only (`EffectDispatcher.swift:244`);
  - `:265`: the `app` category's `launched` line (`KokoSpacesApp.swift:119`) named apart from the Engine's `#<n> launched` event line.
- `docs/spec/persistence-and-recovery.md` "Multiple displays" (`:280`): an event-log bullet listing the display-naming lines as tested on hand-built states only, never read on two displays.
- `e2e/src/oracles/events.ts:78`, `e2e/src/fixtures/events.ts:366` (the Issue's `:229` moved): drop "unverified until live run 1"; live runs of 2026-12-02 parse these keys (`work/consumers.md:45`, M4).
- `skills/koko/SKILL.md:139`: exit 1 also when no day file can be read (`cannot_read_event_log`, `docs/spec/cli.md:80`).

## Plan

One commit per file group: SW-28 and swift.md; manual-checks; the Event log section and the multi-display bullet; the e2e comments; SKILL.md. Then the targeted checks: setup, `swift build --build-tests && scripts/lint.sh`, and `bun test` of `e2e/src/oracles/events.test.ts` (its oracle and fixture comments changed).

## Defaults taken

- `--level debug` in swift.md is `log stream`'s own flag, not a `koko log` flag, so the "nothing unbuilt" criterion still holds.
- `e2e/src/safety/preflight.ts:152` also says "unverified until live run 1", about the Stage Manager key. The Issue names only two comments and that key is not a log key, so it stays.
- `koko log` has no time filter, so manual-checks steps name it as the copy kept after the unified log drops the lines, read by time, not as a 10-minute count.

## Risks

- None to behavior. A predicate typo would silently match nothing for the owner; each is checked with `grep -rn 'subsystem == ' docs`.
