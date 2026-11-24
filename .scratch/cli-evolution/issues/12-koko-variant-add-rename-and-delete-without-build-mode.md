# 12: koko variant-add, variant-rename and variant-delete work without build mode

**What to build:** An agent creates, renames and deletes variants of the workspace a display shows, as the build panel does, but without build mode. Three commands on Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. Three core events are added. `state.json` and `settings.json` keep their shape.

```
koko variant-add <name> [--display <display>] [--json] [--dry-run] [--if-rev <revision>]
koko variant-rename <name|n> <new-name> [--display <display>] [--json] [--dry-run] [--if-rev <revision>]
koko variant-delete <name|n> --yes [--display <display>] [--json] [--dry-run] [--if-rev <revision>]
```

They act on the workspace the display shows, as `koko variant` does (Issue 08). The verbs are flat and hyphenated, like `show-all`, because `koko variant <name|n>` already takes a name, and a variant named "add" would make `koko variant add` ambiguous.

`koko variant-add <name>` adds a copy of the active variant under `name`. The copy has every display configuration of the active variant, with its zones, accordion marks, placements and seats. It is added last and becomes the active one. No window moves, because the copy places every window where it already is. It does what the panel's "New variant…" then Add does (`docs/spec/build-mode-and-templates.md`, "Variants").

`koko variant-rename <name|n> <new-name>` gives that variant `new-name`. The variant keeps its place in the list, and the active variant stays active. Nothing moves. It does what the panel's Rename… does.

`koko variant-delete <name|n> --yes` removes that variant, with its zones and its placements, in every display configuration. Deleting the active variant makes the first remaining variant active and arranges the windows to it, as the panel's Delete… does (`activateVariant`, with the deleted variant's arrangement as the outgoing one). Like the panel's Delete…, it then gathers, for each app the first variant seats and the workspace has no window of, one parked window of that app from a hidden workspace (`gatherSeatedApps`, `activateVariant` step 5), never from the workspace another display shows. Deleting another variant keeps the active one active and moves nothing. The variants after the deleted one move down one number. The panel asks before a delete. The CLI asks for `--yes` instead (owner answer, second round), and the app shows no alert.

Parser (KokoCore, no I/O; usage errors exit 2 before any connection):
- `variant-add` takes exactly one positional, `variant-rename` exactly two, and `variant-delete` exactly one. A missing or an extra positional is a usage error. Quote a name that has spaces.
- A name that is blank after trimming whitespace and newlines is a usage error. The messages are `variant-add needs a name` (for `<name>`) and `variant-rename needs a name` (for `<new-name>`). The name is sent as typed, and the core trims it.
- `variant-delete` without `--yes` and without `--dry-run` is a usage error, `variant-delete needs --yes`. `--dry-run` with or without `--yes` is allowed, as for `delete` (Issue 06). `--yes` is accepted by `delete` and `variant-delete` only. On any other command, `variant-add` and `variant-rename` included, it is an unknown flag.
- `--display` takes Issue 04's display selector. `--window` is an unknown flag on all three commands.

The resolver checks, in this order. The first three steps are Issue 08's steps 1, 2 and 4, run by the same code:
1. The display selector (`focused` by default, `main`, a reading-order ordinal or a key). A display that is not connected is `no_such_display`, with the connected keys in reading order as choices.
2. No busy check (spec, Busy states). Build mode on the named display or on another display does not refuse the command. Neither do the name prompt or the Engine's prompts. Show all refuses only the case in step 5.
3. A display that shows no workspace is `refused` with `that display shows no workspace`.
4. `variant-add`:
   - With `Workspace.maximumVariants` variants already, the command is `refused` with `a workspace has at most 9 variants`. Build the number from the constant.
   - `refusal(forVariantName: name)` is `.taken`: `refused` with `variant <name> exists`, where `<name>` is the trimmed name. The choices are empty.
   - Otherwise: `[.createVariant(named: name, on: display)]` (the event names are suggestions, see Notes).
5. `variant-rename` and `variant-delete` use Issue 08's variant selector. A selector of digits only is a 1-based number. Anything else is a name, matched exactly and case-insensitively. An unknown one is `no_such_variant`, with the choices `"1"`...`"k"` followed by the variant names, in variant order, exactly as `koko variant` gives them.
   - `variant-rename`: if `refusal(forVariantName: newName, renaming: index)` is `.taken`, the command is `refused` with `variant <new-name> exists`, where `<new-name>` is trimmed. The variant's own name in another case is allowed. Otherwise: `[.nameVariant(index, to: newName, on: display)]`.
   - `variant-delete`: with one variant, `refused` with `a workspace keeps one variant`. If the variant is the active one and show all is on (`desk.view == .showingAll`): `refused` with `show all is on`, as `koko variant` is. Otherwise: `[.removeVariant(index, on: display)]`.
   - In both, `index` is the number minus one, because the core's index is 0-based as for `chooseVariant`.
   - The client rejects a blank name, so `.blank` cannot reach the resolver from this client. The switch over `TemplateNameRefusal` is exhaustive with no default (SW-40), so map `.blank` to `refused` with `a variant needs a name`.

The reply:
- `display` is the key of the display used. `focusOnly` is false and `workspace` is null.
- `changed` comes from the revision: with Issue 03, `variants` (names, `active`, and each variant's zones and seats) are in the revision key, so each of the three moves it when it changes anything. A rename to the exact name the variant already has is `ok: true, changed: false`. The same name in another case is `changed: true`. The command does not set Issue 08's `wroteSettings` flag. The `settings.json` copy of the variants mirrors the state, and the revision already reports the change.
- `messages`: when `variant-delete` deletes the active variant, it holds `Zone ids changed; read koko state again.`, in a real run and in a dry run. That is Issue 08's command-layer line, the same constant, and the HUD never shows it. Every other success has `messages == []`, because none of the three events announces anything.
- `--dry-run` handles the events on a copy (Issue 02). It writes neither `state.json` nor `settings.json`, moves no window and keeps the revision.
- `--if-rev` is checked as for every mutation. Because the variants are in the revision key, it guards the variant list the agent read. A variant number taken from a stale read can no longer name the wrong variant.

Focus: none. No command emits `.focus` or `.activateKoko`. `activateVariant` keeps focus, `lastFocused` and every other display as they are (its step 6).

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift, Sources/KokoSpaces/VariantDeleteConfirmation.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandReply.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Tests/KokoCoreTests/VariantTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/build-mode-and-templates.md, skills/koko/SKILL.md, .scratch/cli-evolution/spec.md

**File notes:** `VariantDeleteConfirmation.swift`: the alert's re-check, see Notes. The command parser, request, reply and resolver are from Issues 01, 04 and 08 (KokoCore, find them by type name). `KokoCommand.swift`: the help text. `.scratch/cli-evolution/spec.md`: Release gate item 8 only.

**Blocked by:** 08, 10

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read the Contract (Commands, Display selector, Reply, Error codes and exit codes, Busy states, Revision), Implementation Decisions (Displays, Focus) and Owner answers (second round). The reasons are in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N2. The owner's yes is in `.scratch/cli-evolution/work/owner-answers-2026-11-23-cli-additions.md`, answer 3, with `--yes` required on `variant-delete`. The relay agent sees only this Issue and the docs in `.agent-relay-lite/config.json`, so open them.
- Line numbers are from main at a31ae1a, before Issues 01-10. None of those Issues is built yet. When this one runs, they have landed, so read the merged code and use the names they shipped for `CommandRequest`, `CommandReply`, `CommandParser`, `CommandResolver`, `CommandResolution`, `CommandErrorCode`, `Engine.perform`, `EngineResolution` (with its `messages`), Issue 04's `RandomEngineRun` CLI input, Issue 08's variant selector, its zone-ids constant and its `wroteSettings` flag, and the workspace lookup Issue 08's `applyVariant` uses. Find code by the names given here if it moved.
- `koko variant` (Issue 08) is the sibling. These three commands share its display step, its "shows no workspace" step and its variant selector with its choices. Do not copy them into a second function.

What the core does today:
- The panel's events are `Event.addVariant(named:on:)`, `renameVariant(_:to:on:)` and `deleteVariant(_:on:)`, with their doc comments, at `Sources/KokoCore/Events/Event.swift:66-72`. The reducer calls them at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:113-118`. Before launch, `handle` returns `[]` for them (`:18-23`).
- The rule bodies are in `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift`:
  - `addVariant(named:on:)` is at `:139-156`. The copy is `Variant(name: trimmed, arrangements: workspaces[workspace].arrangements)` (`:150-152`). `arrangements` is the active variant's, every configuration, seats included (`Workspace.swift:33-36`). It appends the copy, makes it active and returns `[]`.
  - `renameVariant(_:to:on:)` is at `:158-168`.
  - `deleteVariant(_:on:)` is at `:170-189`. It refuses the last variant (`:178`). It removes the variant and shifts `activeVariant` down when the removed index is before it (`:183-186`). For the active one, it activates index 0 with the deleted arrangement as `outgoing` and the default `gathers: true` (`:187-188`), so `gatherSeatedApps` runs after the restores (`:102-103`; `WorkspaceState+Seats.swift:101-139`).
  - All three find the workspace through `workspaceOnBuildDisplay` (`:191-196`), which is nil outside build mode or for another display.
- The name rules are `Workspace.refusal(forVariantName:renaming:)` (`Sources/KokoCore/Workspace/Workspace.swift:64-75`): trimmed, `.blank` when empty, `.taken` when another variant has it ignoring case, and the variant at `renaming` may keep its own name. `TemplateNameRefusal` has exactly `.blank` and `.taken` (`Sources/KokoCore/Settings/TemplateNameRefusal.swift:3-9`). The limit is `Workspace.maximumVariants`, 9 (`Workspace.swift:8`).
- `activateVariant(_:ofWorkspaceAt:outgoing:gathers:)` (`WorkspaceState+Variants.swift:39-104`, rules in the doc comment at `:4-38`) restores shown, not-left-alone members of a shown workspace on its display, then gathers seated apps. It never focuses.
- Invariant 11 (`Sources/KokoCore/Workspace/Invariant.swift:30-33`): 1 to 9 variants, `activeVariant` valid, names trimmed, not blank and unique ignoring case. Invariant 12 (`:34-37`): seats in the layout. The bodies already keep both, and the random sequence checks them.
- Show all and build mode exclude each other (invariant 10, `Invariant.swift:28-29`, and `showAll` ends build mode, `WorkspaceState+ShowAll.swift:9-15`). So a guard that only acts during show all never changes what the panel's event does.

The core change, as Issue 08 does for `chooseTemplate` and `chooseVariant`:
- Extract each body into a private function that takes the workspace index, for example `addVariant(named:toWorkspaceAt:)`, `renameVariant(_:to:ofWorkspaceAt:)` and `deleteVariant(_:ofWorkspaceAt:)`. Each panel function becomes `workspaceOnBuildDisplay(display)` followed by its body, with no other change. Keep their doc comments and say there that the CLI twin shares the body.
- Add three twins that find the workspace shown on `display` with no build-display guard: the lookup Issue 08's `applyVariant` uses, or `workspaces.firstIndex { $0.id == desk.shown[display] }` as `cycleVariant` does (`WorkspaceState+Variants.swift:122`). `shownWorkspace(on:)` (`WorkspaceState.swift:109-111`) returns the workspace, not its index.
  - `createVariant(named:on:)`: the add body.
  - `nameVariant(_:to:on:)`: the rename body.
  - `removeVariant(_:on:)`: if `index == activeVariant` and `desk.view == .showingAll`, nothing changes. Otherwise the delete body. This is the core half of the resolver's "show all is on" refusal, as Issue 08's `applyVariant` does nothing during show all. Deleting a variant that is not active during show all goes ahead, because it moves no window.
  - Other names are fine if each doc comment says it is the CLI's unguarded twin of the panel's event. Add the three cases to `Event.swift` next to the panel's, and to the exhaustive switch in `apply(_:)`.
- In build mode on that display, each twin gives exactly the state and effects of the panel's event. The test below checks this.
- `desk.view` and `desk.buildDisplay` are never touched, so invariant 10 holds.
- `settings.variants` follows through `writeVariantsIfChanged()` (`Sources/KokoPlatform/Engine/Engine+Variants.swift:11-17`). `Engine.process` calls it after every event (`Sources/KokoPlatform/Engine/Engine.swift:283`), and Issue 02's request path runs the same step. Add nothing for it. Only numbered workspaces have a copy (`WorkspaceState+VariantDefinitions.swift:10-24`), so a command on an unnumbered workspace changes `state.json` only.

What the app does while a twin lands:
- The panel is a projection of the state: `BuildModePanelModel` is built from `engine.state` on every render (`Sources/KokoSpaces/BuildModePanelView.swift:30`, the variant fields at `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:68-71`), so its row follows a CLI change on the build display at once.
- The Engine closes a variant's Rename… prompt when the build display's variant names change (`Engine.swift:276-282`). A CLI add, rename or delete on the build display's workspace goes through `process`, so the prompt closes and cannot rename a shifted index. Nothing to build.
- The New variant… prompt re-checks the count and the name on confirm (`Engine+Variants.swift:41-47`). After a CLI add reaches nine variants, Add keeps the prompt open and sends nothing. Nothing to build.
- The panel's delete alert (`Sources/KokoSpaces/VariantDeleteConfirmation.swift:9-22`) holds an index and sends `.deleteVariant(index, on: display)` after `runModal`, guarded only by build mode. Events still land while an alert is modal: the workspace delete alert's model says "Hotkeys still fire while the alert is open" (`Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift:38-43`) and re-checks with `isCurrent(in:)` (`Sources/KokoSpaces/DeleteConfirmation.swift:20`). A CLI `variant-delete` of an earlier variant on the build display while the variant alert is open shifts the index. Delete would then delete a variant the owner did not name, which cannot be undone. A CLI rename makes the alert's name stale. Default taken (see Comments): add a pure check in KokoCore, for example `WorkspaceState.isVariant(_ index: Int, named name: String, ofWorkspace id: WorkspaceID, shownOn display: DisplayID) -> Bool`. It is true when `display` still shows workspace `id` and that workspace's variant at `index` is still named exactly `name`. Capture the workspace id before `runModal` (`engine.state.shownWorkspace(on: display)?.id`, so the caller at `Sources/KokoSpaces/BuildModePanelView.swift:126-127` keeps its signature) and send the delete only when the check holds, as `DeleteConfirmation` does with `isCurrent`. No other app code changes.
- The zone layout editor (ADR-0012) is a separate feature. Do not read `.scratch/zone-layout-editor/`. If its draft exists when this Issue runs, ADR-0012's rule (a draft is discarded with a HUD when its workspace or variant changes under it) covers a CLI change as it covers any other.

The command layer:
- `CommandRequest` gains three cases that carry the raw selectors and names, the optional raw display selector, `dryRun` and the optional `ifRevision`, encoded as Issue 04 encodes `switch`. The selectors are resolved in the app, never in the client.
- The resolver needs only `WorkspaceState`. Issue 08's context (the templates) is not used.
- The resolver returns the display it chose in `CommandResolution`, and the zone-ids line as its messages for a delete of the active variant. `EngineResolution.messages` puts it first in the reply, for a real run and a dry run (Issue 02). Nothing in the Engine changes.
- `KokoCommand.help` gains the three commands and the `--yes` rule for `variant-delete`. The pinned help tests compare against `KokoCommand.help` itself and keep passing.
- A variant may be named with digits only, for example "2". It is then reached only by its number, as Issue 08 says for `koko variant`. Say so in `docs/spec/cli.md`.

Random sequences:
- `Tests/KokoCoreTests/Support/RandomEvents.swift`: the header (`:4-22`) asks for a branch for every new case. Next to `variantEvent` (`:244-262`, hooked in `hotkeyPress` at `:180`), add a draw from `escapes` in any view, so that most draws are outside build mode. It picks a connected display at random, sometimes the build display, then one of:
  - `createVariant` with a name from the same list `variantEvent` uses (`:255`: taken, blank and new names);
  - `nameVariant` with an index in `0...count`, so that one index has no variant, and a name from that list;
  - `removeVariant` with an index in `0...count`.
  Keep the probability low, about what `variantEvent` uses (`:249-251`), so the other branches change as little as possible.
- `Tests/KokoCoreTests/RandomSequenceTests.swift`:
  - Give the three twins their own case in the first exhaustive switch, next to the variant case (`:240-244`), and leave that case as it is, so `variantChanges`, `spreads` and `gathers` keep guarding the panel's events and ⌃⌥⌘L and cannot be met by a twin alone. Add the twins to the second exhaustive switch too (`:455-459`).
  - Count in the new case, with three counters declared next to `variantChanges` (`:99`): `cliVariantAdds` (a `createVariant` after which a workspace has one more variant), `cliVariantRenames` (a `nameVariant` that changed a name) and `cliVariantDeletes` (a `removeVariant` after which a workspace has one fewer).
  - Add `#expect(… > 0, "seed \(seed)")` for each next to `:301`, and name them in the doc comment above the test (`:30-55`).
  - If a new draw makes an existing guard counter drop to 0 for a seed, tune the new draw's probability. Never remove or weaken an existing expectation.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift` drives the Engine only through its entry points (`:5-11`). Extend Issue 04's CLI input (the one that sends requests through `engine.perform`) with `variant-add`, `variant-rename` and `variant-delete` requests, with random selectors and names and sometimes `dryRun`. Add no input of its own.
- Issues 04, 07, 08, 09, 13, 14 and 15 edit `RandomEvents.swift` and `RandomSequenceTests.swift` too (spec, Tickets), and the relay runs them one at a time.

Docs:
- `docs/spec/cli.md`: sections for `variant-add`, `variant-rename` and `variant-delete`, with rows in the command index (Issue 10's table: what it does, the Event, the error codes, Issue 12). Cover:
  - the arguments, the variant selector and its choices;
  - the usage errors, including `variant-delete needs --yes`;
  - every refusal with its code and exact reason;
  - that the add is a copy of the active variant with its seats, made active, and moves nothing;
  - that numbers after a deleted variant shift down by one;
  - that deleting the active variant arranges the windows to the first one and can gather a parked window of a seated app from a hidden workspace, and that it gives the zone-ids line;
  - that the app's alert is not shown;
  - that a name of digits only is reached only by number;
  - evidence lines naming the tests below.
- `docs/spec/build-mode-and-templates.md`:
  - "Variants" (`:114`) gains one sentence that links to `cli.md`: `koko variant-add`, `variant-rename` and `variant-delete` do what New variant…, Rename… and Delete… do, outside build mode, on the display named.
  - The panel bullet's last sentence (`:121`, "Delete does nothing if build mode ended while the alert was up.") gains: "or if the variant it named has moved or been renamed meanwhile, for example by a `koko` command".
  - The Names bullet's "The panel's variant events act only on the build display." (`:122`) gains: "the CLI's act on the display named (see cli.md)".
  - Add the new `VariantTests` cases to the evidence line (`:127`).
  - "Multiple displays", Variants bullet (`:217`): add the CLI status from the paragraph below.

Multiple displays: the commands act on the workspace the named display shows, and on no other display. Default `focused` follows ADR-0010. A delete of the active variant restores windows only on the display that shows the workspace (`activateVariant`), and its gather takes windows only from hidden workspaces, never from the workspace the other display shows (`gatherSeatedApps`). Status for the docs: core-tested on fixture A (the twins on the AW2724HF leave the MacBook's workspace unchanged, and the resolver resolves with build mode on either display); Engine-tested on one display; hand-checked on arrangement A in the Release gate (item 8); arrangement B and the lid closed are not tested.

If the build gets too big: split it in two, each with its own tests. Issue 12a: the three twins, their `RandomEvents` branches and counters, and the delete alert's re-check. Issue 12b: the parser, resolver, Engine tests, `RandomEngineRun`, docs and skill. 12a changes nothing a user sees, and 12b needs it.

**Test first:**

Core (`Tests/KokoCoreTests/VariantTests.swift`, whose `desk()` at `:56-66` and `deskWithStacked()` at `:82-91` give the arrangement A desk with KokoBrain and Claude seated in Halves, and "stacked" (Full) active after the second):
- `VariantTests."each variant twin in build mode on that display gives the same state and effects as the panel's event"` (`@Test(arguments:)` over three (panel event, twin event) pairs on `macBook.id`: add "wide", rename 0 to "side by side", delete 1 (the active one, so the effects are restores). Two copies of `deskWithStacked()` after `.setBuildMode(true)` give equal states and equal effects.)
- `VariantTests."variant add outside build mode copies the active variant with its seats and makes it active"` (on `desk()`: the effects are `[]`, the names are `["Variant 1", "wide"]`, `activeVariant == 1`, the copy's `arrangements` equal variant 0's (seats included), `state.windows` unchanged, `desk.view == .normal`, `buildDisplay == nil`, and `expectInvariantsHold` passes)
- `VariantTests."variant rename outside build mode keeps its place and the active variant"` (also its own name in another case)
- `VariantTests."variant delete outside build mode of the active variant arranges the windows to the first one"` (on `deskWithStacked()`, not building: the effects equal those of `."deleting the active variant activates the first, with restores"` at `:619-634`, and `activeVariant == 0`)
- `VariantTests."variant delete outside build mode of a variant before the active one keeps the active one and moves nothing"`
- `VariantTests."the twins refuse a tenth variant, a blank or taken name, the last variant and an index with no variant"` (`@Test(arguments:)`: the state is unchanged and there are no effects)
- `VariantTests."variant delete of the active variant during show all changes nothing, and of another one deletes it"`
- `VariantTests."the twins on fixture A change only the workspace the display named shows"` (on `external.id`, with the focus on the MacBook: the MacBook's workspace is unchanged and no effect names its windows)
- `VariantTests."the panel's delete alert stays current only while its variant keeps its place and name"` (the pure check: true at first; false after a twin delete of a variant before that index, after a twin rename of that variant, and after the display shows another workspace; still true after a twin add, which appends last)

Command layer (fixture A: `Fixtures.launchedState(displays: Fixtures.arrangementA, apps:)`, with the MacBook's workspace holding "side by side" (1) and "stacked" (2), and "stacked" active):
- `CommandParserTests."variant-add, variant-rename and variant-delete take their names and the mutation flags"` (`@Test(arguments:)`: `["variant-add", "wide"]`, `["variant-rename", "2", "tall", "--display", "main", "--json"]`, `["variant-delete", "stacked", "--yes", "--if-rev", "68444:13"]`, `["variant-delete", "2", "--dry-run"]` parse)
- `CommandParserTests."variant-delete needs --yes unless it is a dry run, and a blank or missing name is a usage error"` (`@Test(arguments:)`: `["variant-delete", "2"]` says `variant-delete needs --yes`; `["variant-add", " \n"]` says `variant-add needs a name`; `["variant-rename", "2", "  "]` says `variant-rename needs a name`; `["variant-add"]`, `["variant-add", "a", "b"]`, `["variant-rename", "2"]`, `["variant-add", "wide", "--yes"]` and `["variant-delete", "2", "--yes", "--window", "7"]` are usage errors, each with the message Issue 01's parser gives for a missing argument, an extra argument or an unknown flag. Assert that message and not only the usage code: before the change each of these is an unknown command, which is also a usage error, so a code-only check would pass while the parser is broken. `["variant", "2", "--yes"]` stays a usage error; it passes before too and guards that `--yes` does not reach `variant`. Extend Issue 01's `KokoCommandTests` "never ask koko" case with `["variant-delete", "2"]` and `["variant-add", " "]`; these pass before too, as unknown commands, and guard that the new usage errors still never connect.)
- `CommandResolverTests."variant-add, variant-rename and variant-delete resolve on the display named, with build mode on either display or off"` (`@Test(arguments:)`: `variant-add wide --display main` gives `[.createVariant(named: "wide", on: macBookID)]` and the MacBook's key; with the focus on the AW2724HF and no `--display`, the AW's workspace and key; the same with build mode on the AW and `--display main`; `--display` the key of `Fixtures.sideDisplay`, which fixture A lacks, gives `no_such_display` with fixture A's two keys in reading order. `Fixtures.lidClosed` holds only `externalID`, which fixture A has, so it is not a missing key.)
- `CommandResolverTests."variant-rename and variant-delete take a number or a name, and an unknown one lists the variants"` (`2` and `STACKED` give index 1. `5`, `0` and `wide` give `no_such_variant` with `["1", "2", "side by side", "stacked"]`.)
- `CommandResolverTests."variant-add refuses a taken name and a tenth variant"` (` STACKED ` gives `refused` with `variant STACKED exists` and empty choices. With nine variants, `a workspace has at most 9 variants`.)
- `CommandResolverTests."variant-rename refuses another variant's name and allows its own in another case"`
- `CommandResolverTests."variant-delete refuses the last variant, and the active one during show all"` (after `.showAll`, deleting `1`, which is not active, still resolves)
- `CommandResolverTests."variant-delete of the active variant says zone ids changed, and every other success says nothing"`

Engine (`Tests/KokoPlatformTests/EngineRequestTests.swift`; copy the settings-recording setup of `EngineVariantsTests.swift:19-70` (`Record`, `makeEngine`, `launchedEngine` with `isBuilding: false`), launched on one display outside build mode, with the held `FakeRuntimeStateFile` write of Issue 02's `EngineRequestTests` setup in place of the plain one at `:46`):
- `EngineRequestTests."variant-add writes the variants copy once and moves the revision"` (The reply comes after the held `FakeRuntimeStateFile` write, with `changed: true`, the revision one higher, the display key and `messages == []`. Exactly one settings save after the request, with `[.variants]`, whose `variants[1]` lists `["Variant 1", "wide"]`; count from after the launch, because the launch can write the copy too. No new `FakeWindowSystem.calls`. A `--dry-run` on a fresh Engine replies `changed: true`, keeps the revision, writes neither file and leaves `engine.state` unchanged.)
- `EngineRequestTests."variant-delete of the active variant restores the windows to the first and says zone ids changed"` (`FakeWindowSystem.calls` gains the restores at the first variant's zone frames, `messages == ["Zone ids changed; read koko state again."]`, and `FakeHUD` shows no such text)
- `EngineRequestTests."variant-rename to the name it has answers changed false"` (a new name gives `changed: true`)

- [x] Test first: every case above fails before the change and passes after, except the parser and `KokoCommandTests` rows marked there as passing before too.
- [x] Guard (passes before and after): the existing `VariantTests`, `BuildModeTests`, `BuildModePanelModelTests`, `EngineVariantsTests` and `DisplayChangeTests` cases pass unchanged, including `VariantTests."the panel's events act only on the build display, and outside build mode change nothing"` (`:523-544`). The panel still needs build mode.
- [x] The twins have `RandomEvents` branches and reach `RandomEngineRun` as CLI requests. `cliVariantAdds`, `cliVariantRenames` and `cliVariantDeletes` are above 0 for the three seeds, every other guard counter stays above 0, the invariants hold at every step, and `EngineRandomSequenceTests` passes for its seeds.
- [x] The panel's delete alert sends its delete only while the variant it named is still at that place with that name.
- [x] `docs/spec/cli.md` gains the three commands and their index rows, and `docs/spec/build-mode-and-templates.md` links to them, as listed in Notes.
- [x] `skills/koko/SKILL.md` gains these lines: to make a new arrangement, run `koko variant-add <name>` (a copy of the active variant becomes active and nothing moves), then shape it with `koko template` or `koko zone --window`; `variant-delete` needs `--yes`; after deleting a variant, read `koko state` again, because the numbers after it shift and deleting the active variant changes the zone ids. Also extend the skill's `--yes` rule and its list of commands that take `--display`.
- [x] `.scratch/cli-evolution/spec.md`, Release gate item 8 (`:321`), gains, before its sentence "Each of Issues 11-15 adds its commands to this item", the sentence: "Issue 12: `variant-add`, `variant-rename` and `variant-delete --yes` do what the panel's New variant…, Rename… and Delete… do, outside build mode and on the display named, and `variant-delete` without `--yes` exits 2." Change nothing else in the spec.
- [x] The typecheck check and the full suite pass.

## Comments

### Open points for the owner

1. **The panel's delete alert can delete the wrong variant once the CLI exists (default taken: re-check).** `VariantDeleteConfirmation` sends `.deleteVariant(index, on:)` after a modal alert, checking only build mode (`Sources/KokoSpaces/VariantDeleteConfirmation.swift:19-21`). A CLI delete of an earlier variant on the build display while the alert is open shifts the index, and Delete would remove a variant the owner did not name. A variant delete cannot be undone. This Issue adds a small pure check and the alert's re-check (Notes, "What the app does while a twin lands"), as `DeleteConfirmation` does for workspaces. Cost: one function, one test, two lines in the alert. To drop it, delete that bullet, its test and its checkbox. The race then stays, and it is reachable only while the alert is open.
2. **The core twin of delete refuses the active variant during show all (engineering default, not an owner call).** The approved contract has the resolver refuse it. The core event does nothing in that case too, as Issue 08's `applyVariant` does during show all, so a random or future producer cannot rearrange windows during show all. It does not change what the CLI replies.
3. **Proposed spec.md edits for the main session** (spec.md is not edited by this rewrite):
   - Reply, `messages` bullet (spec.md:130). Old: "the "Zone ids changed" line of `template` and `variant` (Issue 08)." New: "the "Zone ids changed" line of `template` and `variant` (Issue 08), and of `variant-delete` when it deletes the active variant (Issue 12)."
   - Implementation Decisions, Focus (spec.md:258). Old: "`rule-set`, `rule-remove`, `prefer`, `seat` and `unseat` move no window and no focus." New: "`rule-set`, `rule-remove`, `prefer`, `seat` and `unseat` move no window and no focus. `variant-add`, `variant-rename` and `variant-delete` move no focus, and only `variant-delete` of the active variant moves windows (Issue 12)."
   - Implementation Decisions, No ask rule (spec.md:257). Old: "`delete --yes` is the only confirmation, and a command may park the agent's own terminal." New: "`delete --yes` and `variant-delete --yes` are the only confirmations, and a command may park the agent's own terminal." spec.md:92 already names both.
   - Issue 13 proposes an edit to the same spec.md:130 sentence (`seat`'s open-window line), and Issue 15 one to the first sentence of spec.md:258 (`move-workspace` focuses). Apply them together, so that neither replaces the other's text.
4. **For information, not changed here:** the panel's `renameVariant` has no draw in `RandomEvents` today (`variantEvent`, `Tests/KokoCoreTests/Support/RandomEvents.swift:248-262`, draws add, choose and delete only), although its header asks for a branch for every case. This Issue's `nameVariant` draw covers the shared body, and the twin-equivalence test covers the guard. Issue 06's text says `--yes` is accepted by `delete` only. This Issue extends that to `variant-delete`, as spec.md:92 already says.

- Applied: the spec.md edits proposed above are already in spec.md (2026-11-23). Do not apply them again.

### Delivery (2026-11-23, branch issue/12-koko-variant-add-rename-and-delete-without-build-mode)

- Changed: core twins of the panel's variant add, rename and delete; `koko variant-add`, `variant-rename` and `variant-delete --yes` parsed, resolved and routed outside build mode; the panel's delete alert re-checks its variant; random sequences and Engine runs draw the twins; help, cli.md, build-mode doc and SKILL.md updated. Review-round-1 fixes: blank-name refusal rows in the resolver tests, shared `RandomEvents.variantNames`.
- Tests: full suite (`swift test`) at 1587c3e exit 0: KokoCoreTests 388 tests, KokoPlatformTests 1089 tests, 0 failures.
- Reviews: round 1 APPROVED, round 2 APPROVED (after the fix round).
