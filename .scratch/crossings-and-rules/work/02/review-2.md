VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: the drop branch of `recall` is untested, and `Arrangement.replaceZones` does not remap `remembered` | resolved | `replaceZones` (`Sources/KokoCore/Workspace/Arrangement.swift:74-89`) now runs the same overlap remap over `remembered` as over `placements`, through one local helper, so a zone edit keeps the remembered place in the overlapping zone. `recall` (`Workspace.swift:85-99`) still drops a zone place whose zone is gone, which now happens only when the variant lost its zones. The doc comments on both say so. Test `CrossingDisplaysTests."a zone place remembered across a settings.json zone edit follows the overlap rule, or goes with the zones"` goes through a relaunch with edited definitions (`adoptVariantDefinitions`). Edited case: the zones become 0-0.4 and 0.4-1.0, so the old right half overlaps only `zones[1]`. Without the remap, the remembered place would be dropped, the window's placement after the shift-drag back would be free, and it would stay free on `applyVariant(1)`, so the test can fail. Removed case: a free placement. Both cases assert that nothing stays remembered and that no zone placement dangles. Passes in my run. |
| 2 | minor: `delete` and `cancelNewWorkspace` skip `recall` | resolved | `WorkspaceState+Delete.swift:65` and `WorkspaceState+Switch.swift:186` call `workspaces[target].recall(member.id)` after the member is added and before the free placement is set, the same order `moveMember` uses. That also clears the stale `remembered` entries the finding named. Tests `."a window dragged away comes back by a delete of the workspace it joined and goes to its zone in the other variant"` and `."a window dragged away and into a new workspace comes back by Cancel and goes to its zone in the other variant"` assert the variant-2 right-half zone and nothing left remembered. Both pass. "The memory" in `docs/spec/build-mode-and-templates.md:123` names both paths and the zone edit rule. |

## Acceptance criteria re-checked

- [met] Core: on a crossing the source forgets only the member's placement in the active variant for the current configuration; the others stay, keyed by the member id (which `moveMember` keeps). When the member comes back (drag, send), switching to another variant or configuration puts it where that variant remembers it (core tests: drag A→B, drag back, apply variant 2 → its variant-2 zone). — The fixes leave `remember`/`recall`/`moveMember` as reviewed and extend recall to delete and Cancel. `CrossingDisplaysTests` passes in full here, including the round 1 drag/send-back tests and the three new tests.
- [met] Docs: `docs/spec/build-mode-and-templates.md` (The memory), `docs/spec/displays.md`. — "The memory" (`build-mode-and-templates.md:123`) now covers the delete, the Cancel and the zone edit rule, and cites the new tests. `displays.md` is unchanged by the fixes and still states the rule.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — `swift build --build-tests && scripts/lint.sh` exit 0. The targeted Swift suites pass (see Checks). The fixes touch no e2e file, and round 1 ran `bun run typecheck` with exit 0. The full `swift test` and `bun test` are deliver's to run.

## Checks run

- `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `swift test --skip-build --filter 'KokoCoreTests\.(CrossingDisplaysTests|RandomSequenceTests|SwitchTests|NewWorkspaceTests|DeleteTests|MembersOnEveryDisplayTests|OtherDisplayWorkspaceTests|BuildModeOnAnotherDisplayTests|VariantDefinitionsTests|BuildModeTests|VariantTests|TemplateTests|InvariantTests)/'` (bound 300 s): exit 0, 254 tests in 12 suites passed. These are the changed test file plus the suites for `replaceZones` (variant definitions, build mode/templates), `delete`, `cancelNewWorkspace` and the random sequences.
- The runner stopped no command at its bound.
- Not run: the full suite (deliver's), and a hand check on two monitors (owner-only).

## Regressions and scope

No test was weakened or deleted: the test diff only adds tests. The changes stay inside the two findings, plus the doc comments and the spec paragraph that describe them. The local function `remapped` in `replaceZones` and the later `var remapped` dictionary share a name. It compiles and changes no behavior.

## Findings

None open or new.
