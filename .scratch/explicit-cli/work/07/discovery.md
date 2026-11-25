# Issue 07 discovery: workspace-scoped commands name the workspace

## Files that change

- `Sources/KokoCore/Command/CommandParser.swift`: `parseTemplate` (:296), `parseVariant` (:316), `parseSave` (:338), `parseVariantAdd` (:438), `parseVariantRename` (:461), `parseVariantDelete` (:488), `parseSeat` (:512), `parseUnseat` (:536): `--workspace` replaces `--display` in `valueFlags`; a `--display` before `--` is `<command> takes --workspace, not --display`; the last guard is `<command> needs --workspace <workspace>`. Header comment (:6-13).
- `Sources/KokoCore/Command/CommandRequest.swift`: the eight cases carry `workspace: String` (required on decode, the `workspace` key).
- `Sources/KokoCore/Events/Event.swift:79,121,135-151`, `WorkspaceState+Handle.swift`, `+BuildMode.swift:89` (`applyTemplate`), `+Variants.swift:142,163,182,206`, `+Seats.swift:21,34`: the CLI's events take a `WorkspaceID`.
- `Sources/KokoCore/Command/CommandResolver.swift:483-690` (template … unseat, `applyTarget`, `seatTarget`) and `resolveSave` (:705): a `workspaceTarget` helper on `workspace(_:in:)`; `Save.display` becomes optional.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:95-125`, `Engine+Templates.swift:15`: pass the workspace selector.
- Help `Sources/KokoCore/ReadModel/KokoCommand.swift:31-38, 158-201, 218`; `docs/spec/cli.md`; `skills/koko/SKILL.md`; `e2e/src/drivers/koko.ts:133,326-343` and `koko.test.ts:81-95,223`; probes `p05-hud-text-by-ax.ts:72,90`, `p14-drag-pacing-near-divider.ts:35`; `scripts/smoke/cli.py:157`.
- Tests: `CommandParserTests` (rows of the eight commands, the `displayScoped` list loses them, one new parameterized test), `CommandRequestTests`, `CommandResolverTests`, `VariantTests`, `SeatsTests`, `BuildModeTests`, `GatherTests`, `Support/RandomEvents.swift`, `EngineRequestTests`, `KokoCommandTests`.

## Plan

1. Parser + request, test-first (one parameterized test: missing `--workspace`, with and without `--dry-run`; `--display` names `--workspace`).
2. Core events by `WorkspaceID`, test-first in the core suites: shown on the focused display, shown on the other display, hidden (no `.restore`).
3. Resolver + Engine + save; reply `display` is the display showing the workspace, nil (`null`) when hidden.
4. Help, docs, skill, e2e driver/tests/probes, smoke script.
5. Targeted checks.

## Prior art

- Issue 01's folder (`work/01`): the `displayScoped` parameterized parser test and `expectUsage`; here the flag is `--workspace`.
- `activateVariant` (`+Variants.swift:40-105`) already handles a hidden workspace (no effect); `applyTemplate` copies that shape.
- `EngineRequestTests.swapEngine` for a two-display Engine.

## Defaults taken

- Event names: the Issue lists `addVariant`/`renameVariant`/`deleteVariant` as the ones to change and `createVariant`/`nameVariant`/`removeVariant` as the build panel's, but in the code it is the other way round (`createVariant` etc. are `koko variant-add`'s, `addVariant` etc. the panel's). Read by intent ("the build panel's own events are not changed"): the CLI's `createVariant`, `nameVariant`, `removeVariant` take the workspace; the panel's `addVariant`, `renameVariant`, `deleteVariant` keep the display.
- "`display` absent when hidden": the reply writes `"display": null`, as every mutation reply without a display does (CommandReply's same-keys rule).
- Show all refuses only a shown workspace (`template`, `variant`, deleting its active variant); a hidden workspace's arrangement changes and nothing moves.
- `variant --gather` of a hidden workspace is refused (a gather moves windows; spec owner decision: refused when a window would have to move and the workspace is not shown).
- `--display` before `--` only; after `--` it is an operand, as other flags are.
- Multi-display: core and Engine tests only; not hand-checked on two monitors.
