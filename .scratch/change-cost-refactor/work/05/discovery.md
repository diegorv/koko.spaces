Line numbers are at eb97bf0a. Ticket 05: the two Engine event policies in `Engine.process` become exhaustive switches over `Event`.

## Disagrees with the spec

- Spec M2 starts "now" with nothing pending on these lines. `bug-audit-2026-12-01` Issue 10 (ready-for-agent, "settings write lands before the runtime write") is about the renumber block's write order, so it will likely edit `Engine.swift:526-538`. log-architecture 01 and 04 remove or move lines right around it. Re-read the code at the real base before starting.

## Files that change

- New `Sources/KokoPlatform/Engine/Event+EnginePolicy.swift` (SW-30: named after the extended type, like `Engine+Settings.swift`): `extension Event` with two internal computed properties, `resyncsRuleSettings` and `mayChooseProfile`. `Event` is `package enum` with 53 cases (`Event.swift:6`; 53 `case` lines). Each switch lists all 53 with no `default:` (SW-40), grouped by outcome.
- `Sources/KokoPlatform/Engine/Engine.swift`: `:530-537` becomes `if event.resyncsRuleSettings { if renumberRuleSettings(before: before) { ... } }`, keeping the body and the comment at `:526-529`. `:557-561` becomes `event.mayChooseProfile`, keeping the comment at `:552-556` and the `state.isLaunched` guard at `:562` (the guard is not part of the list).
- Tests: the M2 table test (ticket 03) is meant to hold both lists; it does not exist yet (work/03 and the issues folder are empty). Without it this ticket adds its own table test in `Tests/KokoPlatformTests/EventEnginePolicyTests.swift` (SW-42).

## What the code does today

- Renumber list, `Engine.swift:530-537`: `.reorderWorkspace, .renumberWorkspace, .delete` run `renumberRuleSettings(before:)`; `default: break`. If it returns true, the core is handed `ruleSettingsEvent` and `profilesEvent` (`:533-534`).
- Profile list, `Engine.swift:557-561`: `.observed, .displayProfilesChanged` give true; `default: false`. Used at `:562` with `state.isLaunched` and `state.activeProfile != settings.activeProfile`. These two are the only places that assign `activeProfile` in the core (`WorkspaceState+Handle.swift:178`, `WorkspaceState+ProfileChoice.swift:25`), so the list matches the writers.
- `renumberRuleSettings` (`Engine+Settings.swift:224-235`) returns false when no workspace present before has a different number after (`:225-230`). For the three listed events that makes the call cheap and safe. It is a correctness gate for events that remove a workspace: a workspace missing after counts as moved to nil (`:226-228`), and the rules and preferred displays of that number are then dropped (`:231-233`).
- The only places that remove a workspace: `WorkspaceState+Delete.swift:78` (`delete`) and `WorkspaceState+Switch.swift:274` (`cancelNewWorkspace`). The only place that changes a number: `WorkspaceState+Reorder.swift:67`. Mint (`Switch.swift:223-235`) takes the lowest free number and adds a workspace, so nothing in `before` moves.
- Finding, not fixed here: `cancelNewWorkspace` frees its number and the settings are not re-synced. That is right today: a rule can sit on a number no workspace holds (test `EngineRequestTests.swift:2881`, comment "the Settings window can still leave a rule on a number no workspace has"), a new workspace can mint that number, and adding `cancelNewWorkspace` to the list would erase the rule at the cancel. The list is therefore a correctness gate, and the doc comment must say so. A relaunch, a restore of a saved arrangement and a profile change change no number (the only `.number =` in the core is `Reorder.swift:67`), so nothing is lost there.
- a1281ea8 (fix, Engine.swift +4/-2, EngineProfilesTests +67): added `state.isLaunched` to `:562` and the comment at `:554-556`. A scan handled before `.launched` reached the unlaunched core, which drops it and has activeProfile nil, and the Engine wrote that nil over the saved profile. Test: `EngineProfilesTests.swift:188` (observation held, a scan handled first, settings and disk keep "casa").

## Plan (tests first, each seen failing)

1. Table test over all 53 events: expected values written as two exhaustive switches in the test (renumber: three true; profile: two true). It fails to compile when a case is missing. Seen failing by calling the property before it exists, then by flipping one case in the source once it does. Commit `test:`.
2. Add the file and the two switches, with doc comments: the renumber list says why each of the three is in and why `cancelNewWorkspace` is out (above); the profile list says it is explicit and never derived from a family, citing the a1281ea8 bug. Replace the two switches in `process`. Commit `refactor:`.
3. Run `scripts/test-file.sh` on `EngineProfilesTests`, `EngineRequestTests`, `EngineDispatchTests`, and the new test file, plus the typecheck.

## Defaults taken (open questions)

- Two computed properties on `Event`, not a small enum or function: nothing else reads them, and the call sites read well. Internal, not `package`.
- The `isLaunched` guard and the `activeProfile` comparison stay in `process`: they depend on state, the list does not.
- No test for `cancelNewWorkspace` through the Engine is added (none exists: the only hits are in KokoCoreTests); the table test pins that it is not in the list.

## Risks

- Current tests: removing a renumber event is caught (`EngineRequestTests.swift:2445, :2482, :2612, :2769, :2830`, `EngineDispatchTests.swift:989`). Removing `.observed` is caught by `EngineProfilesTests.swift:142`, `.displayProfilesChanged` by `:167` (the launch's `profilesEvent`, `Engine+Launch.swift:47`). Adding an event is caught by none for the renumber list (no Platform test sends `cancelNewWorkspace`) and by none for the profile list except `.launched`, which `:188` would catch by my reading (state nil against settings "casa"). Other events leave state and settings equal in steady state, so the table test is the real net.
- Log-architecture 04 moves log code in `process` but not these blocks: its plan keeps the re-handle at `:529-536` in place and its moved spans are `:472-493, :537-538, :543, :570-586` (`.scratch/log-architecture-2026-12-03/issues/04-*.md`, `work/04/discovery.md:42`). The profile block (`:552-565`) is in no span. Its line numbers shift, and removed lines sit next to both blocks, so land after 04 or re-read.
- Pure refactor: an event missed in a grouped `case` flips a decision silently. The table test is the guard.
