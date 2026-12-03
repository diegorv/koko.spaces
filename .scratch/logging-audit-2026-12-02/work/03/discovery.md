# 03 discovery: a live run judges the events of koko's own process only

Rewritten at 62afe04b for the Issue as cut at triage (the process term only). The earlier draft covered the test subsystem, `RecordingEventLog` and the docs; none of that is in scope. No spec.md for this feature; the Issue holds the evidence, report.md section 8 and D10 the background.

## Files that change (line numbers re-checked at 62afe04b)

- `e2e/src/oracles/events.ts:119`: the `--predicate` value gains ` AND process == "KokoSpaces"`; the other `log stream` arguments stay.
- `e2e/src/oracles/events.test.ts:121`: the `toEqual` on `h.started` expects the new predicate.
- `skills/koko/SKILL.md:124`: `'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'`. The sentence at :127 ("add `AND category == "events"` inside the predicate") still reads correctly: the term is appended anywhere inside the quotes.
- `scripts/smoke/unplug.py:109`: the same term in its predicate.

No Swift change. No other reader in `e2e/src`, `scripts` or `skills` filters koko's unified log (grep of `dev.diegorv.koko-spaces"`); `e2e/src/fixtures/events.ts:206` builds envelopes and needs no `process` field, since `log stream` does the filtering.

## Plan

1. AC4 first: change the pin at `events.test.ts:121`; `scripts/test-file.sh e2e/src/oracles/events.test.ts` fails on the predicate; change `events.ts:119`; green. Commit.
2. AC2 and AC3: edit SKILL.md:124 and unplug.py:109; `python3 -m py_compile scripts/smoke/unplug.py`. Commit.
3. Targeted checks: typecheck (`swift build --build-tests && scripts/lint.sh`), `events.test.ts`, and a grep of the tests for the old predicate string.
4. AC5 is live (`E2E: zones-01` during a `swift test`), after the merge; not run here.

## Prior-art tests

- `e2e/src/oracles/events.test.ts:115-121`: the assertion on the `log stream` arguments (the one changed).

## Defaults taken

- The process name is `KokoSpaces`, the bundle's executable (`scripts/bundle.sh:45`), as the Issue states it.
- `process == "KokoSpaces"` is appended last in every predicate, so the skill's "add `AND category == "events"`" step yields the oracle's terms in a different order, which `log` does not care about.

## Risks

- A koko run from `swift run` or another executable name would log under another process and the oracle would see none of its events. Every live run uses the bundle.
- The process term does not tell two koko builds apart (`work/persistence.md` L12); not needed while one koko runs at a time.
- Only a live run shows that `log stream` applies the term; the unit test pins the string.
