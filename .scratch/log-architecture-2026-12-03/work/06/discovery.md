# 06 discovery

At f4c1c79c. Spec: the folder has no `spec.md`; its `README.md` (costs C3, C4; O7 left out) stands in.

## Census (criterion 1), by importing `e2e/src/fixtures/events.ts` and `parseMessage`

| Group | Fixtures | Parsed | `other` | `other` starting with a digit | Category |
|---|---|---|---|---|---|
| `tested` | 33 | 22 | 11 | 2 (`unmanaged*`) | events |
| `announceLogged` | 1 | 1 | 0 | 0 | events |
| `added` | 13 | 13 | 0 | 0 | events |
| `changed` | 62 | 0 | 62 | 62 | events |
| `dragged` | 12 | 0 | 12 | 12 | events |
| `acted` | 9 | 0 | 9 | 9 | events |
| `stacked` | 3 | 0 | 3 | 3 | events |
| `quitTimeout` | 1 | 0 | 1 | 0 | termination |
| `tapAndHotkeys` | 6 | 0 | 6 | 0 | mouse-tap, hotkeys |
| `accessibility` | 4 | 0 | 4 | 0 | effects, observing |
| total | 144 | 36 | 108 | | |

`other` fixtures that share a prefix with a parsed shape (`#<n> `, `hotkey `/`url `, `announce on `, `dropped park of window `): in category `events`, none. Outside it, `tapAndHotkeys`' `hotkeys off: recording`, `hotkeys on: recording ended` and the two `Hotkey 18 … not registered` lines start with the letters `hotkey`, but they are in categories `hotkeys` the oracle never streams, so they go with their group. `tested.invariant*` contains `#<n>` but not at the start.

## Files that change

- `e2e/src/fixtures/events.ts:1-3` header states the rule; delete `changed` (107-183), `quitTimeout` (185-191), `dragged` (193-216), `tapAndHotkeys` (218-259), `acted` (261-275), `stacked` (277-290), `accessibility` (317-349), and their spreads in `eventFixtures` (351-362).
- `e2e/src/oracles/events.test.ts:4` import; delete the loops over the deleted groups (109-111, 123-148); add one test: a line starting with `<digits> ` is `other`, three literals (a change, a drop, a stacking line).

## Plan

1. Add the structural test first; it passes on the current parser (a characterization test). Mutate `parseMessage` to read `^\d+ ` lines and see it fail, then undo from a saved copy.
2. Delete the seven groups and their tests; rewrite the header.
3. Targeted checks: `bun test src/oracles/events.test.ts src/fixtures/fixtures.test.ts`, `bun run typecheck`, `swift build --build-tests && scripts/lint.sh`; `bun run e2e --profile full --list` diffed against the list taken before (22 lines).

## Prior art and risks

- Copies the shape of the existing `parse as other` tests in `events.test.ts:97-121`.
- `fixtures.test.ts:27` asks for more than 30 fixtures across state, reply and event fixtures; 47 event fixtures stay, so it holds.
- Only `events.test.ts` imports the deleted groups (`run.test.ts`, `safety/fake-mac.ts` import `envelope` only).
- No Swift, spec or scenario file changes.
