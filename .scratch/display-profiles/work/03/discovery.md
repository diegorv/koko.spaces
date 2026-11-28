# Issue 03 discovery: saved arrangements per profile and combination

Builds on `work/01` (slots, `WorkspaceState.slots`, the `usage` code, the `profile` command plumbing) and `work/02` (`chooseProfile` runs before `observe`). Only the differences are listed.

## Files that change

- New `Sources/KokoCore/Displays/SavedArrangement.swift`: per slot the workspace shown and the display it was, and per workspace (id, name) its active variant's `Arrangement` for the current configuration.
- `Sources/KokoCore/Workspace/WorkspaceState.swift:3`: `savedArrangements: [profile: [combination: SavedArrangement]]`, persisted in `state.json` (decodeIfPresent, no schema step); `combination`, the sorted slots (an unclassified display by its key) joined by `,`.
- New `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift`: `saveArrangement`, `applySavedArrangement`, `removeArrangement`, and the state-only `restore(_:)` the display change and the CLI share.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:107` (`decide`): on a change of the set of displays, after `assignWorkspacesToDisplays`, restore the saved arrangement or return the "combinação nova, sem arranjo salvo" line; the re-assert that follows moves the windows once.
- `Sources/KokoCore/Events/Event.swift`, `WorkspaceState+Handle.swift:44`, `Sources/KokoPlatform/Engine/EventLogLine.swift`: events `saveArrangement`, `applyArrangement`, `removeArrangement(combination:)`.
- CLI as `profile` (work/01): `CommandRequest.swift`, `CommandParser.swift:76`, `CommandResolver.swift`, `CommandReply.swift` (`arrangements` listing), `CommandTransportResult.swift`, `KokoCommand.swift`, `KokoCommandHelp.swift`, `CommandLogLine.swift`, `Engine+ReadModel.swift`, `Engine+Command.swift` (`changed` for a save or remove the revision does not see).
- `Sources/KokoCore/ReadModel/ReadModel.swift`: top-level `arrangement` `{combination, profile, saved}`, live only, schema 9; e2e schema 8 to 9.
- Docs: `docs/spec/displays.md`, `docs/spec/cli.md`, `docs/spec/koko-state.md`, `docs/spec/persistence-and-recovery.md`, `GLOSSARY.md`, `skills/koko/SKILL.md`.

## Plan

1. Core tests first, new `Tests/KokoCoreTests/SavedArrangementTests.swift` (copy `ProfileChoiceTests` displays and profiles): the five core criteria. Then the core.
2. Platform test first, new `Tests/KokoPlatformTests/EngineArrangementTests.swift` (copy `EngineProfilesTests.launchedEngine`, with one window): save, list, apply, remove round-trip; save on an empty desk is `usage`. Then parser, request, resolver, reply, Engine.
3. `koko state` `arrangement` and schema 9, then docs.

## Defaults taken

- Saved arrangements live in `state.json`, not `settings.json`: they name workspace and member ids, which only the runtime state holds. A removed profile's arrangements stay there unused.
- Apply = state-only restore (desk per slot, swapping with a display that shows the target, `previous` as a switch; each workspace's saved layout as its active variant's arrangement, then `activateVariant` places members it has no placement for), then `reassertDeskOnNewDisplays`. One effect per window; no new placement rule.
- A saved placement of a member gone from its workspace is dropped; `remembered` stays the live one.
- Automatic apply only on an observation whose display ids change, with a profile active; none and no HUD line without an active profile, so owners without profiles see nothing new. Not at launch or relaunch.
- `apply <combination>` other than the connected one is `refused` (nothing is copied from another combination); `remove <combination>` takes any saved one. Unknown combination: `usage` with the saved ones as choices. No active profile: `refused`. Empty desk = no tracked window.
- HUD: the Issue's Portuguese line verbatim; a skipped workspace "Saved arrangement: <name> no longer exists, skipped".

## Risks

- Exhaustive switches over `Event`, `CommandRequest`, `CommandReply.Outcome`; ReadModel exact-JSON tests and e2e fixtures change with schema 9.
