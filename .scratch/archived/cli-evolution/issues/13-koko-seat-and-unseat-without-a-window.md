# 13: koko seat and koko unseat seat an app in a zone without a window

**What to build:** An agent can say "Slack goes in zone 2 of variant Comms" without a Slack window to snap. This Issue adds two commands on Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. Nothing is launched (D2), no window moves and nothing is focused (UX-16). It adds two core events. `state.json` and `settings.json` keep their shape.

```
koko seat <bundle-id> <zone> [--variant <name|n>] [--display <display>] [--json] [--dry-run] [--if-rev <revision>]
koko unseat <bundle-id> [--variant <name|n>] [--display <display>] [--json] [--dry-run] [--if-rev <revision>]
```

Arguments:
- `<bundle-id>` is taken as typed and matched exactly, as the core compares bundle ids. A blank one, or one that contains whitespace, is a usage error (exit 2), decided before any connection. koko does not check that the bundle id names an installed app: a typo gives a seat that no window ever takes. Issue 11 sets the same rule for `rule-set`. If Issue 11 has shipped, reuse its bundle-id parsing.
- `<zone>` is the zone's `number` in that variant's layout for the current display configuration, as `variants[].zones[].number` prints it in `koko state` (Issue 03). It must be a whole number of 1 or more, else it is a usage error (exit 2). There is no upper cap, as for `koko zone <n>` (Issue 05): a number past the layout is `no_such_zone` from the resolver.
- `--variant` takes Issue 08's variant selector. A selector of digits only is a 1-based variant number, and anything else is a name, matched exactly and case-insensitively. Without `--variant`, the command acts on the active variant. `--variant` with no value is a usage error.
- `--display` takes Issue 04's display selector (`focused` by default, `main`, a reading-order ordinal or a key).
- `--help` prints the command's help and never connects.

The resolver checks, in this order:
1. Issue 04's display selector. A display that is not connected, or a selector that matches none, is `no_such_display`, with the message and choices Issue 04 shipped.
2. No busy check (spec, Busy states). Show all does not refuse either command, because nothing moves. Build mode on that display or on another one does not refuse it. A drag in progress or an open prompt does not refuse it.
3. A display that shows no workspace is `refused` with "that display shows no workspace" (Issue 08, step 4).
4. The variant: `--variant`, or the active variant when it is absent. An unknown variant is `no_such_variant`, with the message and choices Issue 08 shipped: `"1"`...`"k"`, then the variant names, in variant order.
5. `seat` only, the zone. The zones are those of `variants[v].arrangements[currentConfiguration]?.zoneLayout`, in layout order. That is the named variant's layout, not the one on screen. If n is past them, the result is `no_such_zone` with the message "No zone <n> in variant <variant name>" and the choices `"1"`...`"k"`. The choices are empty when that variant has no layout in the current configuration.
6. Otherwise it returns `[.seatApp(app, zone: n, variant: v, on: display)]` or `[.unseatApp(app, variant: v, on: display)]`, where `v` is the 0-based index.

Behaviour:
- `seat`: the app leaves every other zone of that arrangement and goes last in zone n's list, as a snap does (`seatApp`). If it is already last in that zone, nothing changes, and the reply is `ok: true, changed: false`. If it is in that zone but not last, it moves to last, which is a change.
- `unseat`: removes the app from every zone's list in that arrangement. An app with no seat there gives `ok: true, changed: false`. So does a variant with no arrangement in the current configuration.
- Only the arrangement of the current display configuration changes, as for a recorded seat (`docs/spec/build-mode-and-templates.md`, "Seats", "Per variant and configuration"). The variant's other configurations and the other variants keep their seats.
- No window moves and nothing is focused, in any variant. Neither event returns an effect.
- When the command is `seat` and the workspace has a member of that app with a tracked window (left alone or not; see Comments, open point 1), `messages` holds one command-layer line, also in a dry run:
  - for the active variant, "A window of <bundle-id> is open and stays where it is; use koko zone --window to move it.";
  - for any other variant, "A window of <bundle-id> is open and stays where it is; applying variant <variant name> puts it in this seat only when that variant has no place for it yet." `koko zone --window` acts on the active variant's layout and seats the app there (Issue 09), so it is the wrong advice for an inactive variant. See Comments, open point 1.
  - `<bundle-id>` is the argument as typed. The resolver is pure and knows no app names. The HUD never shows this line, because it is not an `.announce` effect (spec, Reply).
- `unseat` adds no message (Comments, open point 2).
- The seat takes effect the next time it is used:
  - a variant change into that variant (`koko variant`, ⌃⌥⌘L, the panel) puts each window the variant does not remember into its app's seat, then gathers from a hidden workspace one parked window of each seated app that has no member in the workspace, a missing member included (`activateVariant` steps 2 and 5, `gatherSeatedApps`);
  - while the variant is active, a new window of the app that opens in the workspace, or joins it, takes its seat;
  - a new window that opens on another display, whose shown workspace does not seat the app, can go to its seat in this workspace when this workspace is shown and has no member of the app yet, in the normal view and for an app with no rule (daily-workflow-gaps Issue 18, `seatingWorkspace`). That window takes the keyboard there, as it does for a recorded seat.
  - A seat never switches a display, and an app rule wins over a seat (GLOSSARY "Seat", "App rule").

The reply:
- `display` is the display used, as a key. `focusOnly` is false and `workspace` is null.
- `changed` comes from the revision. With Issue 03, each variant's `zones[].apps` for the current configuration is in the revision key, so a seat that changes anything moves the revision. Do not set Issue 08's `wroteSettings` flag. The `settings.variants` copy follows through `writeVariantsIfChanged`, as after a panel action. It holds the current configuration's seats of numbered workspaces only, and the revision key holds those and the unnumbered workspaces' too, so any seat change that writes the settings copy also moves the revision.
- `--dry-run` handles the event on Issue 02's copy. It replies with what `changed` would be and the same message, and writes nothing.
- `--if-rev` is checked by the Engine before the resolver runs (Issue 02). A seat moves the revision, and so does any change to a variant's zones. So `--if-rev` also guards the zone number the agent read from `koko state`.
- The trust and ready checks apply as for every mutation.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift, Sources/KokoCore/Workspace/Arrangement.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/, Tests/KokoCoreTests/SeatsTests.swift, Tests/KokoCoreTests/GatherTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/build-mode-and-templates.md, GLOSSARY.md, skills/koko/SKILL.md, .scratch/cli-evolution/spec.md

**File notes:** The command parser, request and resolver are from Issues 01, 04 and 08 (KokoCore; find them by type name). `KokoCommand.swift`: the help text. `Sources/KokoPlatform/`: wherever Issues 02-04 route a command to `perform`. `CommandParserTests`, `CommandResolverTests` and `EngineRequestTests` are the suites Issues 01, 02 and 04 create. `.scratch/cli-evolution/spec.md`: Release gate only.

**Blocked by:** 03, 08, 10

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read these sections first: Contract (Commands, Display selector, Zone number, Reply, Error codes and exit codes, Busy states, Revision), Implementation Decisions (Pure parts in KokoCore, Engine request path, Displays, No launches, Focus) and Owner answers (second round). The full contract is in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N3. The owner's yes is in `work/owner-answers-2026-11-23-cli-additions.md`, answer 4. No Out of Scope line named seats, so this is new scope the owner took. `docs/spec/build-mode-and-templates.md` "Not covered" keeps "Listing or editing seats in the panel or the overlay": the CLI is neither.
- Line numbers are from main at a31ae1a, before any Issue of this feature is built. Find the code by the names given if it moved.
- Issues 01-10 run first and add the names this Issue builds on: `CommandRequest`, `CommandReply`, `CommandParser`, `CommandResolver`, `CommandResolution` (display, `focusOnly`, `workspace`, and `wroteSettings` from Issue 08), `CommandErrorCode`, `Engine.perform` with `EngineResolution` (events, `messages`, payload, `refine`), the dry run on a copy, and the `RandomEngineRun` CLI input from Issue 04. Issue 08 adds the variant selector with its `no_such_variant` choices, and the "that display shows no workspace" step. Read their merged code first and use the names they shipped. Reuse Issue 08's display step, "shows no workspace" step and variant selector as Issue 08 shipped them (Issue 12 shares them too); do not copy them into a second function. Issues 11 and 12 may have landed too: if Issue 11 has, reuse its bundle-id parsing.
- Blocked by 03 because `variants[].zones` gives an inactive variant's zone numbers and puts its seats in the revision key, by 08 for the variant selector, and by 10 for the skill file.

What the core does today:
- `seatApp(_:in:ofWorkspaceAt:)` (`Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:2-13`) seats an app in the arrangement in use only: `workspaces[index].arrangements[currentConfiguration]`. `Workspace.arrangements` is the active variant's (`Sources/KokoCore/Workspace/Workspace.swift:30-36`). It calls `Arrangement.unseat` first (`Sources/KokoCore/Workspace/Arrangement.swift:20-26`; that drops a list left empty), then appends. It returns silently when the arrangement is nil. A variant's arrangements are `Variant.arrangements` (`Sources/KokoCore/Workspace/Variant.swift:5-13`), keyed by display configuration (`WorkspaceState.currentConfiguration`, `Sources/KokoCore/Workspace/WorkspaceState.swift:101`).
- A seat is recorded today only by `snap(..., recordsSeat: true)` (`Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:33-51`, the `seatApp` call at `:39-41`), from a drop or ⌃⌥⌘F-n, and from Issue 09's `putWindowInZone`.
- `reseat(_:ofWorkspaceAt:)` (`WorkspaceState+Seats.swift:15-42`) runs when a window of the app takes a free placement or leaves the workspace (`moveMember`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:51`; `cross`, `:82`; a free drop, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:111`). It moves the app's seat in the arrangement in use to the zone of another window of that app in the workspace, or drops it when no such window sits in a zone. A CLI seat on the active variant follows this rule like a recorded one (Comments, open point 3).
- `seatedZone` (`:44-49`), `seatingWorkspace` (`:51-78`) and `seatNewcomer` (`:80-99`) read only the arrangement in use, so a seat in an inactive variant does nothing until that variant is applied.
- `activateVariant(_:ofWorkspaceAt:outgoing:gathers:)` (`Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:39-104`, rules in the doc comment at `:4-38`) works in this order: step 1, a member the incoming variant already places keeps that placement; step 2, a member it does not place goes to its app's seat; step 5 gathers (`gatherSeatedApps`, `WorkspaceState+Seats.swift:101-139`). A seat in an inactive variant therefore does not move a window that variant remembers (Comments, open point 4).
- An app rule decides the workspace and the seat decides the zone inside it: `followAppRules` calls `seatNewcomer` for the windows it placed (`Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:44-79`, `:77`), and `seatingWorkspace` returns nil for a ruled app (`WorkspaceState+Seats.swift:64-66`).
- Invariant 12 (`Sources/KokoCore/Workspace/Invariant.swift:34-37`, checked at `Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:153-169`) requires, in every arrangement of every variant and configuration: each seated zone is in the layout, no list is empty, and an app appears once. `unseat`-then-append keeps all three.
- `settings.variants` is `WorkspaceState.variantDefinitions` (`Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift:10-24`, seats through `VariantSeat.seats(of:)`, `Sources/KokoCore/Settings/VariantSeat.swift:13-18`, zone numbers from 1). It covers numbered workspaces only, so a seat on an unnumbered workspace lives in `state.json` alone. `Engine.process` calls `writeVariantsIfChanged` (`Sources/KokoPlatform/Engine/Engine.swift:283`, `Sources/KokoPlatform/Engine/Engine+Variants.swift:11-17`) after every event. Issue 02's request path runs the same step, so nothing is added for the settings write. `persist` writes `state.json` before any effect, because a seat change is a `.other` change (`Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:16-22`).
- During show all, `desk.shown` keeps each display's workspace (`Sources/KokoCore/Workspace/Desk.swift:6`, `showAll` at `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:9-15` does not touch it), so "the workspace the display shows" is defined in every view.
- The variant cases of `Event` are at `Sources/KokoCore/Events/Event.swift:63-72`, and their reducer branches at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:111-118` in `apply(_:)` (`:37`). `handle` ignores every event before launch (`:17-23`).

The core change:
- Add `Arrangement.seat(_ app: BundleID, in zone: ZoneID)`, which does `unseat(app)` then `seats[zone, default: []].append(app)`. `seatApp(_:in:ofWorkspaceAt:)` calls it, so the snap and the CLI cannot drift. `SeatsTests` is the guard.
- Add two events next to the variant cases, with doc comments that say they come from the CLI, address a variant by its 0-based index (as `chooseVariant` and Issue 08's `applyVariant`) and a zone by its 1-based number in layout order (as `putFrontWindowInZone`, Issue 09's `putWindowInZone` and `VariantSeat.zone`), and move no window:
  - `seatApp(BundleID, zone: Int, variant: Int, on: DisplayID)`;
  - `unseatApp(BundleID, variant: Int, on: DisplayID)`.
  These names are the ones the decision doc proposed. The Swift event cases do not clash with the `WorkspaceState.seatApp(_:in:ofWorkspaceAt:)` method, but name the new rule bodies differently, for example `seat(_:inZone:ofVariant:on:)` and `unseat(_:ofVariant:on:)`, in `WorkspaceState+Seats.swift`.
- `seat` body: find the workspace shown on `display` (`workspaces.firstIndex { $0.id == desk.shown[display] }`). Check that the variant index exists, that the variant has an arrangement for `currentConfiguration` with a layout, and that `number - 1` is a zone index of that layout. Then call `Arrangement.seat(app, in: zones[number - 1].id)` on that arrangement, write it back and return `[]`. Any failed check changes nothing and returns `[]`. A display that is not connected shows nothing, so it changes nothing too.
- `unseat` body: the same lookup without the zone. `Arrangement.unseat(app)` on that arrangement, if it exists, then return `[]`.
- Neither body reads `desk.view`, `desk.buildDisplay`, `drag`, `namePrompt` or `focusedDisplay`, and neither touches placements, windows, members, `lastFocused` or focus. For the active variant, the result equals `seatApp` on the same zone id.
- Add both to the exhaustive switch in `apply(_:)`. Let the compiler find the other exhaustive switches over `Event`: today they are the two in `Tests/KokoCoreTests/RandomSequenceTests.swift` (`:143-250` and `:425-460`, its `break` list at `:455-459`).

The command layer:
- `CommandRequest` gains `seat` and `unseat` cases carrying the raw bundle id, the zone number (`seat` only), the optional raw variant and display selectors, `dryRun` and the optional `ifRevision`. Encode them in the shape Issue 04 chose for `switch`, and round-trip them in the suite where Issue 01 or 04 tests request encoding. The selectors are resolved in the app, never in the client.
- The server builds one Issue 02 mutation per request, as for `switch`, with a `resolve` closure that calls `CommandResolver`. The resolver's context needs nothing new: no templates, no settings.
- Put the lookups next to the rules they mirror, as small functions on `WorkspaceState` (Issue 05's pattern). For example, `variantZones(ofWorkspaceAt:variant:) -> [Zone]` for the `no_such_zone` choices, used by the `seat` body too, so the resolver and the reducer count zones the same way. For the active variant, this list is the same one `zones(on:)` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:184-190`) gives.
- The open-window message checks `workspaces[index].members.values.contains { $0.app == app && $0.window != nil }`. "Active" means `v == workspaces[index].activeVariant`.

Random sequences:
- `Tests/KokoCoreTests/Support/RandomEvents.swift`: the header (`:4-21`) says a new event case gets a branch. Add `seatEvent(_:)` next to `variantEvent` (`:244-262`), hooked into `hotkeyPress` (`:177-213`) after it and drawn from `escapes`, like the other late branches, so other seeds change little. With a small chance (about 0.02), in any view:
  - the display is mostly a connected one, sometimes a gone one;
  - the variant index is in `0...count`, so one index has no variant;
  - for `seatApp`, the bundle id is mostly one of the workspace's members' apps or one of the simulated desk's (`"app.\(n % 4)"`, `:661`), and sometimes `"app.closed"`, which no window has. The zone is in `1...k+1`, so one number runs past the layout;
  - for `unseatApp`, the bundle id is mostly one that variant seats.
- `Tests/KokoCoreTests/RandomSequenceTests.swift`:
  - in the first switch (`:143-250`), add `seatChanges` (a `.seatApp` after which `state.workspaces != before.workspaces`) and `unseatChanges` (the same for `.unseatApp`). For either event, record an Issue when `effects` is not empty, or when anything but `workspaces` changed;
  - add `#expect(seatChanges > 0)` and `#expect(unseatChanges > 0)` next to `:301`;
  - name both in the doc comment above the test (`:30-55`);
  - add both cases to the `break` list of the second switch (`:455-459`).
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift`: extend Issue 04's CLI input, the one that sends requests through `engine.perform`, with `seat` and `unseat` requests (random bundle id, zone, variant selector and display selector, sometimes a dry run). Add no input of its own. `EngineRandomSequenceTests` must keep passing for its seeds.
- Issues 04, 07, 08, 09, 12, 14 and 15 also edit `RandomEvents.swift` and `RandomSequenceTests.swift`, and the relay runs them one at a time (spec, Tickets).

Docs:
- `docs/spec/cli.md`:
  - add a section headed "seat and unseat" (the anchor `#seat-and-unseat` is linked below) with the arguments, the selectors (`--variant` as for `koko variant`; the zone as `variants[].zones[].number`), the resolver order, the refusals with their codes and messages, the two open-window lines, "no window moves, nothing is focused, not refused in show all or build mode", `changed` from the revision, and when the seat takes effect;
  - say what it does not do. It does not move a window the variant already remembers (D6). On the active variant, a later free drop or send of a window of that app in the same workspace moves or drops the seat, as for a recorded seat (`reseat`). koko does not check the bundle id. It launches nothing;
  - add two rows to the command index Issue 10 built (command, what it does, the Event, the error codes `no_such_display`, `no_such_variant`, `no_such_zone`, `refused`, and Issue 13);
  - add evidence lines naming the tests below.
- `docs/spec/build-mode-and-templates.md`, "Seats: which app goes in which zone" (`:129-143`):
  - the opening paragraph's last sentence (`:133`) "There is no Save step and no UI that lists seats: koko records them from what you do." becomes "There is no Save step and no UI that lists seats: koko records them from what you do, and `koko seat` records one with no window (`[cli.md](cli.md#seat-and-unseat)`); `koko state` lists them." See [seat and unseat](../../../../docs/spec/cli.md#seat-and-unseat).
  - "To remove a seat" (`:141`) adds "or run `koko unseat <bundle-id>`";
  - the evidence line (`:143`) adds the new `SeatsTests` and `GatherTests` cases.
- `GLOSSARY.md` "Seat" (`:67-69`): after "Snapping a window to a zone seats its app there;" add "`koko seat` seats an app with no window;". Keep the rest.
- `skills/koko/SKILL.md` gains, in plain words with no decision tags (Issue 10):
  - an app rule picks the workspace a new window of an app joins, and a seat picks the zone inside a workspace's variant. A rule wins: a ruled app's new window goes to the rule's workspace and takes its seat there when that workspace seats it. Name `koko rules` only if it is in `docs/spec/cli.md`'s command index;
  - to give an app that is not open a zone, seat it with `koko seat <bundle-id> <zone> --variant <n> --display '<key>' --if-rev <rev>`. Its next window goes to the seat, and applying that variant gathers a parked window of it from a hidden workspace. Seating opens nothing: the skill's rule that no command launches an app still holds, so tell the owner to open the app when its window is needed now;
  - `seat` moves no open window. For an open window on a shown workspace, use `koko zone <n> --window <key>`, which also records the seat in the active variant;
  - on the active variant, a seat lasts as a snapped one does: a later free drop, send or crossing of a window of that app in the same workspace moves or drops it;
  - the bundle id of an open app is `windows[].bundleId` in `koko state`. For a closed app, use the source the skill gives for `rule-set` if Issue 11 added it, otherwise `osascript -e 'id of app "Name"'`. It is matched exactly, case included, and koko does not check it;
  - add `seat` and `unseat` to the skill's list of commands that take `--display` on two displays;
  - verify with `koko state`: the app is in that variant's `zones[].apps`.
- `.scratch/cli-evolution/spec.md`, Release gate:
  - the paragraph before item 1 already names the commands of Issues 11-13 among those that write `settings.json`; leave it;
  - item 8 gains, before the sentence "Each of Issues 11-15 adds its commands to this item": "`seat` and `unseat` (Issue 13): `seat <bundle-id> <n> --variant <m>` moves no window and `koko state` shows the app in that variant's `zones[].apps`; with a window of that app parked in a hidden workspace, `koko variant <m>` then gathers it into zone n; `unseat` removes the seat."
  - Change nothing else in spec.md.
- `scripts/smoke/cli.py` is not changed here.

**Test first:**
- `SeatsTests."seating an app in an inactive variant changes only that variant's arrangement and moves no window"`. Start from `desk()` (`Tests/KokoCoreTests/SeatsTests.swift:45-49`). Enter build mode, add a variant "B" with `.addVariant(named: "B", on: main)` (it becomes active), and leave build mode. Give variant 0 a second configuration's arrangement with one seat, set by hand. `handle(.seatApp(notes, zone: 2, variant: 0, on: main))` returns `[]`. Variant 0's arrangement for the current configuration seats `[right: [notes]]`, its other configuration is unchanged, variant 1, `windows`, `members`, every placement, `lastFocused` and `focusedDisplay` are unchanged, and `expectInvariantsHold` passes.
- `SeatsTests."seating an app moves it out of its other zone and puts it last in the zone"`. Seat Chrome in zone 1, then in zone 2: `[right: [chrome]]`, and zone 1's list is gone. Then seat Notes in zone 2 and Chrome in zone 2 again: `[right: [notes, chrome]]`. Seating Chrome there once more changes nothing.
- `SeatsTests."the seat event on the active variant gives the same seats as ⌃⌥⌘F1"`. Two copies of `desk()`. One gets `put(&state, window: 61, inZone: 1)` (`:65-70`). The other gets `handle(.seatApp(chrome, zone: 1, variant: 0, on: main))`. Their `arrangements[currentConfiguration]?.seats` are equal (the placements differ, because only the snap moves the window).
- `SeatsTests."unseating an app removes its seat in that variant only"`. With Chrome seated in variants 0 and 1, `.unseatApp(chrome, variant: 0, on: main)` empties variant 0's seats and keeps variant 1's. A second identical event and an unseat of an app with no seat change nothing. Both return `[]`.
- `SeatsTests."a seat event that names nothing changes nothing"` (`@Test(arguments:)`). The rows are a display that is not connected, a variant index with no variant, a variant with no arrangement in the current configuration, a variant with an arrangement and no layout, and zone 3 on Halves. The state is unchanged, and there are no effects.
- `SeatsTests."a seat event during show all or in build mode on either display records the seat and moves no window"` (`@Test(arguments:)`). Start from `TwoDisplayDesk.launched()` (`Tests/KokoCoreTests/Support/TwoDisplayDesk.swift:24-27`). The rows are `.showAll`, build mode on the MacBook and build mode on the AW2724HF. A `.seatApp` on the AW2724HF's workspace, variant 0, zone 1, returns `[]` and seats the app there. `windows`, `desk.view` and `desk.buildDisplay` are unchanged, and `expectInvariantsHold` passes.
- `SeatsTests."on fixture A a seat event through the AW2724HF seats the AW's workspace and leaves the MacBook's alone"`. Start from `TwoDisplayDesk.launched()`, with focus on the MacBook (`TwoDisplayDesk.focus`). `.seatApp(…, on: TwoDisplayDesk.external.id)` changes only the arrangement of the workspace the AW2724HF shows. The MacBook's workspace is unchanged, and there are no effects.
- `SeatsTests."an app seated by the seat event while closed opens its next window in that seat"`. Seat Notes in zone 2 of the active variant with no Notes window. Then observe a Notes window opening on the main display. Its placement is zone 2 and its effect is one `.restore` at `rightHalf`, as `."dropping a window on a zone seats its app there, ..."` (`:126-142`) shows for a recorded seat.
- `GatherTests."a seat event on an inactive variant, then applying it, gathers the app's parked window from a hidden workspace"`. Start from `desk(seats: [:])` (`Tests/KokoCoreTests/GatherTests.swift:85-103`). `.seatApp(spotify, zone: 1, variant: 0, on: main)` returns `[]`. Then `.chooseVariant(0, on: main)` gives the effects and memberships of `."a variant change gathers a seated app's parked window from a hidden workspace into its zone"` (`:151-168`).
- `CommandParserTests."seat and unseat take their arguments, --variant, --display and the mutation flags"`. Table rows: `seat com.tinyspeck.slackmacgap 2`, `seat com.tinyspeck.slackmacgap 2 --variant 2 --display main`, `seat com.tinyspeck.slackmacgap 1 --variant Comms --dry-run --json`, `unseat com.tinyspeck.slackmacgap --if-rev 68444:13`, and flags in another order.
- `CommandParserTests."seat and unseat with a missing, extra or malformed argument are usage errors"`. Table rows: `seat`, `seat com.a`, `seat com.a 0`, `seat com.a x`, `seat '' 1`, `seat 'com.a b' 1`, `seat com.a 1 extra`, `unseat`, `unseat com.a extra`, `--variant` with no value, and an unknown flag. Each exits 2, and the transport closure is never called. `seat --help` prints help and never connects.
- `CommandResolverTests."seat resolves the display, the variant and the zone number to seatApp"`. Use fixture A with focus on the AW2724HF, and a workspace there with variants `["side by side", "stacked"]`, the first active. `seat com.tinyspeck.slackmacgap 2` gives `[.seatApp(slack, zone: 2, variant: 0, on: externalID)]` with reply display `externalID.key`. `--variant 2` and `--variant STACKED` give `variant: 1`. `--display main` names the MacBook's workspace.
- `CommandResolverTests."seat checks the zone against the named variant's layout, not the active one"`. With the active variant in Halves and variant 2 in Thirds, `seat X 3 --variant 2` resolves. `seat X 3` gives `no_such_zone` with `["1","2"]` and the message "No zone 3 in variant side by side". A variant with no layout here gives `no_such_zone` with `[]`.
- `CommandResolverTests."seat and unseat refuse an unknown variant, a display that is not connected and a display that shows no workspace"`. `--variant 5` and `--variant wide` give `no_such_variant` with `["1","2","side by side","stacked"]`. `--display 3` gives `no_such_display` with the connected keys. A state edited so that a connected display has no entry in `desk.shown` gives `refused` with "that display shows no workspace", as Issue 08's test does.
- `CommandResolverTests."seat with an open window of the app adds the line for its variant, and unseat adds none"`. Rows: the active variant gives the `koko zone --window` line, an inactive one gives the "applying variant <name>" line, a left-alone window of the app gives the line for its variant too, no window of the app (or only a missing member) gives `[]`, and `unseat` with a window open gives `[]`.
- `CommandResolverTests."seat and unseat resolve during show all and in build mode on either display"`.
- `CommandResolverTests."unseat resolves to unseatApp with the variant and needs no zone"`.
- `EngineRequestTests."koko seat on an inactive variant writes its seat to the settings and moves no window"`. Build the Engine from fakes as `EngineVariantsTests` does (`launchedEngine(record:)` and `Record`, `Tests/KokoPlatformTests/EngineVariantsTests.swift:21`, `:60-72`). Add a variant with `openNewVariant`/`confirmNewVariant` in build mode (`:150-152`), so "Variant 1" is inactive, then leave build mode.
  - A dry run of `seat com.tinyspeck.slackmacgap 2 --variant 1` replies `changed: true`, writes nothing and leaves `engine.state` unchanged.
  - The real run replies after the held `FakeRuntimeStateFile` write, with `changed: true`, the display key and `messages == []`. `record.fields` gains exactly one `[.variants]`, `record.settings.last?.variants[1]?[0].seats == [VariantSeat(zone: 2, apps: [slack])]`, `FakeWindowSystem.calls` gains nothing, and the revision moved by one.
  - `unseat com.tinyspeck.slackmacgap --variant 1` empties the seats with one more write. Running it again replies `changed: false` and writes nothing.

Changes to existing tests: none. The two exhaustive switches in `RandomSequenceTests` gain the new cases, and no existing expectation changes.

If the build gets too big: split the core (the two events, `Arrangement.seat`, `SeatsTests`, `GatherTests`, `RandomEvents`, `RandomSequenceTests`) from the commands (parser, resolver, `EngineRequestTests`, `RandomEngineRun`, docs, skill, Release gate). Try one Issue first: two small rule bodies and two resolver branches.

Multiple displays: a seat belongs to a workspace's variant, not to a display. `--display` only picks which workspace, and the zone resolves in whichever display later shows it (build-mode-and-templates.md, "Multiple displays", `:219`). Status to record in `docs/spec/cli.md` and in that bullet: core-tested on fixture A (the AW2724HF case above), Engine-tested on one display, and hand-checked on arrangement A in Release gate item 8. Arrangement B, the lid closed and three displays are not tested.

- [x] Test first: every case named in Test first fails before the change and passes after.
- [x] Guard (passes before and after): the existing `SeatsTests`, `GatherTests`, `VariantTests`, `PutInZoneTests`, `VariantDefinitionsTests` and `EngineVariantsTests` cases pass unchanged. ⌃⌥⌘F-n and a drop record seats exactly as before.
- [x] `seatApp` and `unseatApp` have `RandomEvents` branches and reach `RandomEngineRun` as CLI requests. `seatChanges` and `unseatChanges` are above 0 for the three seeds, neither event ever returns an effect, every other guard counter stays above 0, and the invariants hold at every step. `EngineRandomSequenceTests` passes for its seeds.
- [x] `docs/spec/cli.md` documents `seat` and `unseat` and has their index rows. `docs/spec/build-mode-and-templates.md` "Seats" and `GLOSSARY.md` "Seat" link to them, as listed in Notes.
- [x] `skills/koko/SKILL.md` has the lines listed in Notes, and every command and flag in them is in `docs/spec/cli.md`'s command index.
- [x] The spec's Release gate item 8 carries the text in Notes.
- [x] The typecheck check and the full suite pass.

## Comments

### Open points for the owner

Each has a default that the Issue above builds. A different answer changes only this Issue and its docs.

1. **The open-window line for an inactive variant.** The approved line says "use koko zone --window to move it". `koko zone --window` snaps in the active variant's layout and seats the app there (`WorkspaceState+Zone.swift:33-51`, `seatApp` at `WorkspaceState+Seats.swift:7-13`). For `seat --variant <inactive>`, that advice would move the window into the wrong layout and record a second seat in another variant. Default built: the approved line for the active variant. For another variant: "A window of <bundle-id> is open and stays where it is; applying variant <variant name> puts it in this seat only when that variant has no place for it yet." The alternative is the approved line in both cases. Two smaller cases keep the approved line by default: a left-alone window counts as open, though `zone --window` refuses it ("window <key> is left alone", Issue 09), and during show all `zone --window` is refused until a `switch` ends it. The alternative for a left-alone window is no line, or the line without its advice.
2. **No line for `unseat`.** The approved text puts the open-window line under a bullet that covers both commands, but its advice (move the window into the seat) has no meaning after an unseat. Default built: `unseat` adds no message.
3. **A CLI seat on the active variant is only as lasting as a recorded one.** When the workspace has a window of the app, `reseat` (`WorkspaceState+Seats.swift:15-42`) moves the seat to that window's zone, or drops it, the next time a window of that app there takes a free placement or leaves (a ⇧-drop, a send, a crossing). This is today's rule for every seat ("the last snap wins"). No change proposed. `docs/spec/cli.md` and the skill state it. Making CLI seats ignore `reseat` would be a new rule.
4. **A seat in an inactive variant does not move a window that variant remembers.** `activateVariant` step 1 (memory) comes before step 2 (seat) (`WorkspaceState+Variants.swift:8-11`). This is the deferred D6 in `work/cli-additions-decision.md`. Documented, no change.
5. **Proposed spec.md edit (Contract, Reply, `messages`, spec.md:130).** The spec lists the command-layer lines the HUD never shows, and this Issue adds one. Issue 12 proposes an edit to the same sentence, so apply both together. Old: "`delete`'s destination line (Issue 06) and the "Zone ids changed" line of `template` and `variant` (Issue 08)." New: "`delete`'s destination line (Issue 06), the "Zone ids changed" line of `template` and `variant` (Issue 08) and of `variant-delete` when it deletes the active variant (Issue 12), and `seat`'s open-window line (Issue 13)." This edit is for the spec's owner, not for the relay agent, which changes only the Release gate.

- Applied: the spec.md edits proposed above are already in spec.md (2026-11-23). Do not apply them again.

### 2026-11-24 delivery (branch `issue/13-koko-seat-and-unseat-without-a-window`)

- Built `koko seat` and `koko unseat`: the `seatApp`/`unseatApp` core events, parser, resolver, Engine routing, help, random-run coverage, and the cli.md, build-mode-and-templates.md, GLOSSARY and skill docs.
- Review round 1: APPROVED (`work/13/review.md`). Finding 1 (minor): the `.cli` weight stays at 12, and the `together(menuSwitch, callsReleased)` order dependence is recorded in `follow-ups.md`. Finding 2 (optional nit) not changed: the order matches `rule-set`. Finding 3: no change needed.
- Full suite: 1108 tests in 79 suites passed, exit 0 (`test-logs/cli-evolution/13-deliver.log`).
