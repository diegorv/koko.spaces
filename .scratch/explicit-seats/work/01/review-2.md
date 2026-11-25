VERDICT: APPROVED

## Previous findings

| # | Finding (review.md) | Status | Evidence |
|---|---|---|---|
| 1 | minor: a plain `koko zone` in build mode on the build display seats the app but `acted.variant` stays nil | resolved | `CommandResolver.swift:217-219` (front form, `seatsOnSnap(on: display)`) and `:290` (`--window` form, `seatsOnSnap(on: target.display)`) now set the active variant when `seats \|\| seatsOnSnap` holds, the same condition the snap uses (`WorkspaceState+Zone.swift`). New CommandResolverTests case "a plain zone while building on the build display names the active variant it seats" checks both forms with variant 2 active, so it fails on the old `seats ? … : nil`. EngineRequestTests' plain `koko zone` test (outside build mode, `acted.variant == nil`) still passes. `docs/spec/cli.md:185` says the same. |
| 2 | minor: the event log drops `seats` | resolved | `EventLogLine.swift:96`, `:99-100` append ` seat` when the flag is set. EventLogLineTests "a zone snap says seat only when it asks to seat the app" pins all four lines (with and without the flag, both events). `e2e/src/fixtures/events.ts` `putWindowInZone` source text now matches the Swift source, and `fixtures.test.ts` (which checks that text is in the source) passes; `putWindowInZoneSeat` adds the seat line. |
| 3 | minor: no test that a ⌘Tab bring-in or a gather keeps the seats of both workspaces | resolved | SeatsTests "a ⌘Tab bring-in keeps the seats of both workspaces, the one it leaves too" seats chrome in workspace 2 where chrome's only window sits, then brings it in with build mode on; GatherTests "a gather keeps the seats of both workspaces, the hidden one it takes the window from too" seats spotify in hidden workspace 2 and gathers its window. In both, `reseat` on the source workspace would find no other member of the app in a zone and unseat it (`WorkspaceState+Seats.swift:59-75`), so each test can fail if `reseat` returns to `moveMember`. |

## Acceptance criteria re-checked

- [met] Core: `snap` seats only while building on the build display (or when the event asks for it, for `--seat`); `reseat` is no longer called by a send, a crossing, a bring-in or a gather; a free drop or ⇧-drop calls it only while building on the build display. Tests in `SeatsTests`: a snap outside build mode leaves `seats` unchanged; one in build mode seats; a free drop outside build mode keeps a `koko seat` seat; a send and a crossing keep the seats of both workspaces. Existing tests that expected the old recording change because the decision changed: list them in Comments. — The fixes leave the core unchanged; the only `reseat` call is still `WorkspaceState+Pointer.swift:116` behind `seatsOnSnap`. The new bring-in (SeatsTests) and gather (GatherTests) tests now pin the "no reseat on bring-in or gather" part. SeatsTests (42 tests) and GatherTests (9) pass.
- [met] `koko zone` gains `--seat`: `CommandRequest.zone` carries it, the resolver sends the snap with seating, and the reply's `acted.variant` names the variant seated (CommandParserTests, EngineRequestTests). Without `--seat` the reply's `messages` say nothing about seats. — The resolver now also names the variant for a plain build-mode snap that seats (finding 1). `--seat` paths unchanged. CommandResolverTests (83) and EngineRequestTests (80) pass; the plain `koko zone` engine test still checks `messages == []`.
- [met] Docs: `docs/spec/build-mode-and-templates.md` (Seats: Recording, Removing, the "To remove a seat" paragraph), `docs/spec/send-and-hotkeys.md` (F-keys place only), `docs/spec/cli.md` (`koko zone`, `--seat`), help, `skills/koko/SKILL.md` (the rules saying `zone` records a seat and that a drop or send moves it). — `docs/spec/cli.md:185` now names `acted.variant` for a plain build-mode snap that seats. The help line on `acted.variant` (`KokoCommand.swift:216`) still lists only "seat, unseat and zone --seat" (finding 1 below).
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — Targeted checks: `swift build --build-tests && scripts/lint.sh` exit 0; `scripts/test-file.sh` exit 0 for CommandResolverTests, GatherTests, SeatsTests, EventLogLineTests and EngineRequestTests; in `e2e`, `bun test src/fixtures src/oracles && bun run typecheck` exit 0 (29 pass, 0 fail). The full suite is deliver's to run.

## Checks run (this re-review)

- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` on Tests/KokoCoreTests/CommandResolverTests.swift (83 passed), GatherTests.swift (9), SeatsTests.swift (42), Tests/KokoPlatformTests/EventLogLineTests.swift (18), EngineRequestTests.swift (80): each exit 0.
- `cd e2e && bun test src/fixtures src/oracles && bun run typecheck`: exit 0, 29 pass, 0 fail.
- The runner stopped no command at its bound (no exit 124).
- No test was weakened or deleted in the fix commit; it touches only the files listed for the three findings. Not run: the full suite (deliver's). Not hand-checked: the panel line on screen and two-monitor behavior (owner-only).

## Findings

1. **minor**, `Sources/KokoCore/ReadModel/KokoCommand.swift:216`: the help says `acted.variant` is the variant "seat, unseat and zone --seat changed", but a plain `koko zone` that seats in build mode now reports it too, so the help printed by `koko --help` no longer lists every command that sets it. The fix step left it on purpose. Fix: say "seat, unseat and a zone that seats (with --seat, or while building on the build display) changed", and update the KokoCommandTests line that pins this prose, if one does.
