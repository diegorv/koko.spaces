# 08: koko template and koko variant rearrange a display without build mode

**What to build:** Three commands on Issue 04's command contract: the parser, the `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. Two core events are added. `state.json` and `settings.json` do not change shape.

`koko template <name> [--display <display>] [--json] [--dry-run] [--if-rev <revision>]` applies a template's zones to the workspace shown on the display, as choosing the template in the build panel does. It changes the active variant, for the current display configuration only. It moves each zoned window to the new zone that overlaps its old one most, carries the seats over the same way, and mints new zone ids. Free windows stay where they are. Build mode is not entered.

`koko variant <name|n> [--display <display>] [--json] [--dry-run] [--if-rev <revision>]` makes that variant of the workspace shown on the display the active one, and arranges every window to its placement or seat, as choosing it in the build panel and ⌃⌥⌘L do (daily-workflow-gaps Issues 01 and 04). This is D1's preset apply. Build mode is not entered.

`koko templates` prints the template names as a JSON array: the built-ins in `BuiltInTemplates.all` order, then the owner's in the order they were saved. It is a read and needs neither trust nor launch.

Two new core events, `applyTemplate(Template, on: DisplayID)` and `applyVariant(Int, on: DisplayID)`, run the same rule bodies as `chooseTemplate` (the remap) and `chooseVariant` (`activateVariant`), without the build-display guard. The index of `applyVariant` is 0-based, as for `chooseVariant`; the CLI's `n` is 1-based. The existing `chooseTemplate` and `chooseVariant` keep their guards and call the same code. In build mode on that display, the new event gives exactly the state and effects the panel's event gives.

The resolver checks, in this order:
1. Issue 04's display selector (`focused` by default, `main`, a reading-order ordinal or a key). A display that is not connected is `no_such_display`.
2. Issue 04's busy check (a drag, an open prompt, a pending desk re-assert), plus the fourth case the spec's Busy section lists for `template` and `variant` only: build mode on another display is `busy`. Build mode on the named display is allowed.
3. Show all on is `refused` with "show all is on" (default taken, see Notes).
4. A display that shows no workspace is `refused` with "that display shows no workspace".
5. `template`: the name is matched against the template list, exactly and case-insensitively, after trimming. An unknown name is `no_such_template`, with every template name as a choice, in `koko templates` order.
6. `variant`: a selector of digits only is a 1-based variant number, anything else is a name matched exactly and case-insensitively (variant names are unique in a workspace ignoring case). An unknown one is `no_such_variant`, with the choices `"1"`...`"k"` followed by the variant names, in variant order. These are the `number` and `name` of the workspace's `variants` in `koko state` (Issue 03), so an agent can plan the command without a refusal.
7. Otherwise it returns `[.applyTemplate(template, on: display)]` or `[.applyVariant(n - 1, on: display)]`.

The reply's `display` is the display used. On success, `messages` holds "Zone ids changed; read koko state again.", for both commands and also in a dry run. The command layer adds this text as the resolution's messages (Issue 02's `EngineResolution.messages`): it is not an `.announce` effect, so the HUD does not show it (spec, Reply, which lists it). No `--yes` is needed.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandReply.swift, Sources/KokoCore/Command/CommandResolver.swift (from Issues 01 and 04; follow wherever those Issues put them), Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/Engine/ (wherever Issues 02-04 put the request handling), Tests/KokoCoreTests/BuildModeTests.swift, Tests/KokoCoreTests/VariantTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandReplyTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/cli.md, docs/spec/build-mode-and-templates.md

**Blocked by:** 04

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read the Premises rows "D1's preset is a template with apps" and "Template and variant apply work outside build mode", the Contract (Commands, `koko templates`, Zone number, Reply, Error codes and exit codes, Busy) and Open questions (`koko template` needs no `--yes`).
- Line numbers are from main at e4cd69e. Issues 01-04 land before this one and add the command files, so find the code by the names given if it moved.
- Owner question with a default: no `--yes`. Templates are zones only (`docs/decisions/mvp-02-scope.md:32`, "Your own templates"; daily-workflow-gaps Issue 04 kept them so). A template moves no window out of the workspace, so roadmap decision 4b's "a template with apps replaces members" does not arise.
- This extends the spec's three busy cases with build mode on another display, for `template` and `variant` only. The spec's Busy section lists it, and Issue 04's Notes leave room for it in the busy check.
- Do not read or edit `.scratch/zone-layout-editor/`. Applying a template is immediate, with no Save step (UX-1, `docs/decisions/ux-decisions.md:6`). The busy refusal for build mode on another display keeps a CLI apply away from build mode and any editor draft (ADR-0012).

What the core does today:
- `Event.chooseTemplate(Template, on: DisplayID)` and `Event.chooseVariant(Int, on: DisplayID)` are at `Sources/KokoCore/Events/Event.swift:47` and `:65`. The reducer calls them at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:97-98` and `:111-112`.
- `chooseTemplate(_:on:)` is at `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:67-93`, with its doc comment at `:56-66`. Its guard at `:68-70` needs non-empty zones, `display == desk.buildDisplay`, a connected display and a workspace shown there. The body replaces the active variant's zones through `Arrangement.replaceZones` (which mints the zone ids and moves seats) and restores each shown, not-left-alone zoned window in window-key order.
- `chooseVariant(_:on:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:105-113`. It finds the workspace with `workspaceOnBuildDisplay` (`:167-172`) and calls `activateVariant(_:ofWorkspaceAt:outgoing:gathers:)` (`:32`, rules at `:4-31`). `cycleVariant` (`:92-103`) refuses in show all, then calls the same function.

The core change:
- Rename the body of `chooseTemplate` to `applyTemplate(_:on:)`, whose guard drops `display == desk.buildDisplay` and adds `desk.view != .showingAll`. `chooseTemplate` becomes the build-display guard followed by `applyTemplate`. Update both doc comments.
- Add `applyVariant(_:on:)` next to `chooseVariant`: show all off, a workspace shown on the display, then `activateVariant(index, ofWorkspaceAt:)` with its default `gathers: true`. An index with no variant changes nothing, as `activateVariant` already does.
- Add both events to `Event.swift` with doc comments, and to the exhaustive switch in `WorkspaceState+Handle.swift`.
- `desk.view` and `desk.buildDisplay` are never touched, so invariant 10 holds. Invariants 3 (every member has a placement) and 12 (seats are in the layout) must hold after `applyTemplate` mints new zone ids. They do because the code is `chooseTemplate`'s, and the random sequence checks it.
- Default taken: both events do nothing during show all, and the resolver refuses with "show all is on". ⌃⌥⌘L already refuses in show all, and a panel choice cannot happen then, because build mode ends show all.

The command layer:
- The template list is `BuiltInTemplates.all + settings.templates`, the same list the build panel shows (`Sources/KokoCore/BuildMode/BuildModePanelModel.swift:63`). `Sources/KokoCore/Zones/BuiltInTemplates.swift:9` has the built-ins. `Sources/KokoCore/Settings/UserSettings+Templates.swift:9-15` shows that template names are unique ignoring case, so a case-insensitive match finds at most one. The Engine holds `settings` (`Sources/KokoPlatform/Engine/Engine.swift:52-56`). It passes the list in the resolver's context, next to the prompt flags Issue 04 passes. The resolver is pure and reads no settings itself.
- Variant names are unique ignoring case within a workspace (`Workspace.refusal(forVariantName:renaming:)`, `Sources/KokoCore/Workspace/Workspace.swift:68-75`). A variant named "2" is reached only by its number, the same way an all-digit workspace name is.
- `koko templates` is a read through Issue 02's read request, so it sees templates the owner has just saved. When koko is not running it exits 69, as `ping` does. It does not read `settings.json` from disk. It takes no `--json` (spec, Commands).
- The wire: `CommandRequest` gains `templates`, encoded as `{"command":"templates","protocol":1}`. `CommandReply` gains a `templates` success shape that carries `app`, `ok: true`, `protocol` and `templates` (a string array) and writes no ping key, for example `{"app":"0.4.0 (57)","ok":true,"protocol":1,"templates":["Halves","Thirds"]}`. The client prints only the array, encoded with `JSONEncoder` and `[.prettyPrinted, .sortedKeys]`, plus `"\n"`, as Issue 03 prints `state`. A successful run prints nothing on stderr. After `finish()` the read gives no value and the reply is `shutting_down`.
- The panel's events run through `Engine.process`, which calls `writeVariantsIfChanged` (`Sources/KokoPlatform/Engine/Engine+Variants.swift:11-17`). A CLI apply goes through the same `process` (Issue 02), so `settings.variants` follows exactly as it does after a panel choice. Add nothing for it.
- The template prompts (`isNamingTemplate`, `renamingTemplate`) and the variant prompts (`isNamingVariant`, `renamingVariant`) are already `busy` through Issue 04's check. That check also keeps the CLI from closing a prompt the owner is typing in.

Random sequences:
- `RandomEvents` (`Tests/KokoCoreTests/Support/RandomEvents.swift`, header `:4-21`: "A new event case gets a branch here") gains a draw from `escapes`, like `templateWhileBuilding` (`:227-233`) and `variantEvent` (`:245-261`). The draw is `applyTemplate` with a random built-in on a random connected display, and `applyVariant` with an index in `0...count`, so one index has no variant. It draws in any view, so that most draws are outside build mode. Hook it next to `:177-178`.
- `RandomSequenceTests` (`Tests/KokoCoreTests/RandomSequenceTests.swift`): add `templateApplies` (the arrangements changed) and `variantApplies` (an active variant changed) next to `templateMoves` and `variantChanges` (`:85`, `:97`, `:208-209`, `:235-237`), expect each to be above 0 (`:283`, `:295`), and add both cases to the exhaustive switch at `:447-451`.
- `RandomEngineRun` (`Tests/KokoPlatformTests/Support/RandomEngineRun.swift`) drives the Engine only through its entry points (`:5-11`), so the events reach it as a CLI request through `engine.perform`. Add `template` and `variant` requests next to the input Issue 04 adds for `switch`. If Issue 04 added none, add one `Input` case for a CLI request here.
- This Issue edits `RandomEvents.swift` and `RandomSequenceTests.swift`, as daily-workflow-gaps Issues 18 and 19 do. Run it after they merge, or rebase. Issues 04, 07 and 09 edit them too, and the relay runs them one at a time.

Docs:
- `docs/spec/cli.md` gains `template`, `templates` and `variant`. Cover the arguments, the selectors, the refusals with their codes, the zone-ids message, "no `--yes`", and the evidence lines for the tests below.
- `docs/spec/build-mode-and-templates.md`: "Choosing a template" (`:85`) and "Variants" (`:114`) each gain one sentence that links to `cli.md` and says the CLI applies outside build mode. "Multiple displays" (`:214`) says the CLI applies to the display named, with this Issue's status: core-tested on fixture A, hand-checked on arrangement A in the manual check, arrangement B and the lid closed not tested.

**Test first:**
- `BuildModeTests."applyTemplate outside build mode changes the display's zones and moves zoned windows to the overlapping zone"` (Thirds over Halves on the main display: a right-half window goes to the right third and is restored there, and a free window stays. `desk.view` stays `.normal`, `buildDisplay` stays nil, and `expectInvariantsHold` passes)
- `BuildModeTests."applyTemplate in build mode on that display gives the same state as chooseTemplate"` (two copies of one building state: `handle(.applyTemplate(t, on: build))` and `handle(.chooseTemplate(t, on: build))` give equal states and equal effects)
- `BuildModeTests."applyTemplate on fixture A changes only the display named"` (`Fixtures.arrangementA`: applied on the MacBook, the AW2724HF's workspace keeps its arrangements and no effect names its windows)
- `BuildModeTests."applyTemplate during show all changes nothing"`
- `VariantTests."applyVariant outside build mode arranges each window to its seat"` (a second variant that seats the app of a shown window in the left zone: after the event, the window's placement is that zone, it is restored at its frame, and the active variant is 1)
- `VariantTests."applyVariant in build mode on that display gives the same state as chooseVariant"` (as for templates, with equal states and equal effects)
- `VariantTests."applyVariant during show all or with no variant at that index changes nothing"`
- `CommandResolverTests."a template name is matched without case and an unknown one lists the names"` (`thirds` resolves to Thirds. A user template follows the built-ins in the choices. `Nope` gives `no_such_template` with the names in order)
- `CommandResolverTests."a variant is matched by number or name and an unknown one lists them"` (`2` and `STACKED` each resolve to `applyVariant(1, on:)`. `5` and `wide` give `no_such_variant` with `["1","2","side by side","stacked"]`)
- `CommandResolverTests."template or variant with build mode on the other display is busy"` (fixture A, building on the AW2724HF, `--display main`. With building on the named display, the command resolves)
- `CommandResolverTests."template or variant during show all or on a display that shows nothing is refused"`
- `CommandParserTests."template and variant take a name and the mutation flags, and templates takes none"` (a missing name, an extra argument and an unknown flag are usage errors, and the transport closure is never called)
- `CommandReplyTests."a templates reply encodes as one sorted line"` (the exact line from Notes; it decodes back to an equal value)
- `KokoCommandTests."templates prints the names as a JSON array"` (exact string, from a fake `ask` reply holding the built-ins and one user template)
- `EngineRequestTests."koko template answers with the zone ids changed message"` (Engine from fakes, outside build mode: the reply comes after the held `FakeRuntimeStateFile` write, with `changed: true`, the display used and `messages == ["Zone ids changed; read koko state again."]`. `FakeWindowSystem.calls` holds the restores at the new zones' frames, and `FakeHUD` shows no such message)

- [ ] Test first (SW-20): every case named in Notes fails before the change and passes after.
- [ ] Guard (passes before and after): the existing `BuildModeTests`, `VariantTests`, `SeatsTests`, `BuildModePanelModelTests` and `UserTemplatesTests` cases pass unchanged, including `BuildModeTests."choosing a template on a display other than the build display changes nothing"`. The panel still needs build mode.
- [ ] `applyTemplate` and `applyVariant` have a branch in `RandomEvents` and reach `RandomEngineRun` as CLI requests. The `templateApplies` and `variantApplies` counters in `RandomSequenceTests` are above 0 for the three seeds, every other guard counter stays above 0, and the invariants hold at every step.
- [ ] `docs/spec/cli.md` gains `template`, `templates` and `variant`. `docs/spec/build-mode-and-templates.md` links to it, as listed in Notes.
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (arrangement A, the owner's real apps; back up `settings.json` first and restore it byte for byte, because a template choice rewrites `settings.variants`; never close or quit Herdr or T3 Code):
  - `koko template Thirds --display main` lays out the MacBook's workspace again in thirds with no build panel, and the AW2724HF does not move;
  - `koko variant 2` arranges the owner's seated apps on the focused display;
  - `koko template Nope` exits 3 and `--json` lists the names;
  - `koko templates` lists the seven built-ins, then the owner's templates;
  - with build mode open on the AW2724HF, `koko template Halves --display main` exits 4 with `busy`.

## Comments
