# 13: koko seat and koko unseat seat an app in a zone without a window

**What to build:** An agent says "Slack goes in zone 2 of variant Comms" without a Slack window to snap. Two commands on Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. Nothing is launched (D2) and no window moves (UX-16). `state.json` and `settings.json` keep their shape.

```
koko seat <bundle-id> <zone> [--variant <name|n>] [--display <display>]
koko unseat <bundle-id> [--variant <name|n>] [--display <display>]
```

- The workspace is the one the display shows (Issue 04's display selector; `refused` with "that display shows no workspace" when it shows none). `--variant` defaults to the active variant and takes Issue 08's variant selector (`no_such_variant` with choices).
- `<zone>` is the zone's `number` in that variant's layout for the current display configuration, as `variants[].zones[].number` prints it (Issue 03). Past the layout: `no_such_zone`, with choices `"1"`...`"k"`, empty with no layout.
- `seat`: the app leaves every other zone of that arrangement and goes last in the zone's list, as a snap does. Already last in that zone: `changed: false`.
- `unseat`: removes the app's seat in that arrangement. No seat: `changed: false`.
- Only the current display configuration changes, as for a recorded seat.
- No window moves and nothing is focused, in any variant. When the workspace has an open window of the app, `messages` holds "A window of <app> is open and stays where it is; use koko zone --window to move it." For an open window on a shown workspace, `zone --window` (Issue 09) is the right command, and it records the seat itself.
- Not refused during show all, because nothing moves.
- The reply: `display` is the display used. `changed` comes from the revision: with Issue 03, every variant's seats are in the revision key.
- The seat takes effect when it is next used: a variant change gathers seated apps into their zones (`gatherSeatedApps`), and a new window of the app takes its seat.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift, Sources/KokoCore/Workspace/Arrangement.swift (read), the command parser, request and resolver from Issues 01, 04 and 08 (KokoCore, find them by type name), Tests/KokoCoreTests/SeatsTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/build-mode-and-templates.md, skills/koko/SKILL.md

**Blocked by:** 03, 08, 10

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Commands, the selectors, Zone number, Reply) and Owner answers (second round). The full contract is in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N3, and the owner's yes in `work/owner-answers-2026-11-23-cli-additions.md` (answer 4). No Out of Scope line named seats; this is new scope the owner took.
- Line numbers are from main at 85141a6, before Issues 01-10. Find the code by the names given if it moved.

What the core does today:
- `seatApp(_:in:ofWorkspaceAt:)` (`Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:7-12`) seats an app in the arrangement in use only (`workspaces[index].arrangements[currentConfiguration]`, which is the active variant's). It unseats first (`Arrangement.unseat`, `Sources/KokoCore/Workspace/Arrangement.swift:21`), so invariant 12 (an app sits in at most one zone of an arrangement) holds.
- A seat is recorded today only by snapping a live window (docs/spec/build-mode-and-templates.md, "Seats").
- `gatherSeatedApps(intoWorkspaceAt:on:)` (`WorkspaceState+Seats.swift:110`) runs on a variant change.

The core change:
- Two new core events that address a variant's arrangement by index for the current configuration: a seat event (app, 1-based or 0-based zone position as you choose and document, variant index, display) and an unseat event (app, variant index, display). The bodies reuse `Arrangement.unseat` and the append of `seatApp`; for the active variant they give the same arrangement `seatApp` gives.
- Neither returns an effect. `settings.variants` follows through `writeVariantsIfChanged` in `Engine.process`.
- Each gets a `RandomEvents` branch and a `RandomSequenceTests` counter. Issues 12, 14 and 15 edit the same two files, and the relay runs them one at a time.

**Test first:**
- `SeatsTests."seating an app in an inactive variant changes only that variant's arrangement and moves no window"` (`expectInvariantsHold` passes, no effects)
- `SeatsTests."seating an app moves it out of its other zone in that arrangement"`
- `SeatsTests."the seat event on the active variant gives the same arrangement as a snap"`
- `SeatsTests."applying the variant afterwards gathers an open window of the seated app into the zone"`
- `CommandResolverTests."seat resolves the variant and zone number and refuses as listed"` (fixture A; `--variant 2`; a zone past the layout gives `no_such_zone` with choices)
- `CommandResolverTests."seat with an open window of the app adds the message"`
- `CommandParserTests."seat and unseat take their arguments and the mutation flags"`

- [ ] Test first: every case above fails before the change and passes after.
- [ ] Guard (passes before and after): the existing `SeatsTests`, `VariantTests` and `PutInZoneTests` cases pass unchanged.
- [ ] The events have `RandomEvents` branches and reach `RandomEngineRun` as CLI requests; their counters are above 0 and the invariants hold at every step.
- [ ] `docs/spec/cli.md` gains the two commands and their index rows. `docs/spec/build-mode-and-templates.md` "Seats" gains one sentence that links to it.
- [ ] `skills/koko/SKILL.md` gains: a rule picks the workspace, a seat picks the zone, and a rule wins (GLOSSARY "App rule", "Seat"); seat a closed app instead of asking the owner to open it; `seat` moves no open window.
- [ ] The spec's Release gate item 8 gains these commands.
- [ ] The typecheck check and the full suite pass.

## Comments
