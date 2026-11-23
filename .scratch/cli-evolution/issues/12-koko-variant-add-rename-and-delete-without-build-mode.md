# 12: koko variant-add, variant-rename and variant-delete work without build mode

**What to build:** An agent creates, renames and deletes variants of the workspace a display shows, as the build panel does, without build mode. Three commands on Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. `state.json` and `settings.json` keep their shape.

```
koko variant-add <name> [--display <display>]
koko variant-rename <name|n> <new-name> [--display <display>]
koko variant-delete <name|n> --yes [--display <display>]
```

They act on the workspace the display shows, as `koko variant` does (Issue 08). The verbs are flat and hyphenated, as `show-all` is, because `koko variant <name|n>` already takes a name and a variant named "add" would be ambiguous.

- The resolver runs Issue 08's steps 1, 2 and 4: the display selector (`no_such_display`), no busy check, and `refused` with "that display shows no workspace".
- `variant-add`: a copy of the active variant, with its placements and seats in every display configuration, is added last and becomes the active one. No window moves. A blank name is a usage error (exit 2). A name another variant has, ignoring case, is `refused` with "variant <name> exists". A tenth variant is `refused` with "a workspace has at most 9 variants".
- `variant-rename`: Issue 08's variant selector (digits are a 1-based number, anything else a name); an unknown one is `no_such_variant` with the same choices. The new name follows the same rules, and a variant may keep its own name in another case.
- `variant-delete`: without `--yes` it is a usage error unless it is a `--dry-run`, as `delete` (owner answer, second round). The last variant is `refused` with "a workspace keeps one variant". Deleting the active variant activates the first one and arranges the windows to it, and `messages` holds "Zone ids changed; read koko state again.". During show all, deleting the active variant is `refused` with "show all is on", as `koko variant` is.
- The reply: `display` is the display used. `changed` comes from the revision: variant names, and with Issue 03 their zones, are in the revision key.
- Focus: none beyond what `activateVariant` does when the active variant is deleted.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift, the command parser, request and resolver from Issues 01, 04 and 08 (KokoCore, find them by type name), Tests/KokoCoreTests/VariantTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/build-mode-and-templates.md, skills/koko/SKILL.md

**Blocked by:** 08, 10

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Commands, the selectors, Reply, exit codes, Busy states) and Owner answers (second round). The full contract is in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N2, and the owner's yes in `work/owner-answers-2026-11-23-cli-additions.md` (answer 3).
- Line numbers are from main at 85141a6, before Issues 01-10. Find the code by the names given if it moved.

What the core does today:
- `Event.addVariant(named:on:)`, `renameVariant(_:to:on:)` and `deleteVariant(_:on:)` are at `Sources/KokoCore/Events/Event.swift:68-72`.
- Their rule bodies are in `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift`: `addVariant` at `:145-156`, `renameVariant` at `:162-169`, `deleteVariant` at `:177-189`. Each is guarded by `workspaceOnBuildDisplay` (`:193-196`), which is nil outside build mode or for another display. The name rules are `Workspace.refusal(forVariantName:renaming:)`, and the limit is `Workspace.maximumVariants` (`Sources/KokoCore/Workspace/Workspace.swift:8`).

The core change, as Issue 08 does for `applyTemplate` and `applyVariant`:
- Extract each body into a function that takes the display and finds the workspace shown there with no build-display guard. Add three unguarded twin events, one per body, named in Issue 08's style. The existing events become the build-display guard followed by the same body, and their doc comments are updated.
- In build mode on that display, each twin gives exactly the state and effects of the panel's event.
- `settings.variants` follows through `writeVariantsIfChanged` in `Engine.process`, as after a panel action. Add nothing for it.
- Each twin gets a `RandomEvents` branch drawn in any view, and `RandomSequenceTests` gains a counter for each that is above 0 for the three seeds. Issues 13, 14 and 15 edit the same two files, and the relay runs them one at a time.

**Test first:**
- `VariantTests."each variant twin in build mode on that display gives the same state and effects as the panel's event"` (`@Test(arguments:)` over add, rename and delete)
- `VariantTests."variant add outside build mode copies the active variant and makes it active"` (`expectInvariantsHold` passes, no effect is returned)
- `VariantTests."variant delete outside build mode of the active variant arranges the windows to the first one"`
- `VariantTests."the twins refuse a tenth variant, a taken name and the last variant"`
- `CommandResolverTests."variant-add, variant-rename and variant-delete resolve on the display named and refuse as listed"` (fixture A, building on the other display or not at all)
- `CommandParserTests."variant-delete needs --yes unless it is a dry run"`
- `EngineRequestTests."variant-add writes the variants copy and moves the revision"`

- [ ] Test first: every case above fails before the change and passes after.
- [ ] Guard (passes before and after): the existing `VariantTests`, `BuildModeTests` and `BuildModePanelModelTests` cases pass unchanged. The panel still needs build mode.
- [ ] The twins have `RandomEvents` branches and reach `RandomEngineRun` as CLI requests; their counters are above 0 and the invariants hold at every step.
- [ ] `docs/spec/cli.md` gains the three commands and their index rows. `docs/spec/build-mode-and-templates.md` "Variants" gains one sentence that links to it.
- [ ] `skills/koko/SKILL.md` gains: add a variant, then apply a template or snap windows to shape it; `variant-delete` needs `--yes`.
- [ ] The spec's Release gate item 8 gains these commands.
- [ ] The typecheck check and the full suite pass.

## Comments
