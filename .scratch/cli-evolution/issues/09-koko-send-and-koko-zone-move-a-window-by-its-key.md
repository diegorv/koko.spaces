# 09: koko send and koko zone move a window by its key

**What to build:** `koko send <workspace> --window <key>` and `koko zone <n> --window <key>` act on the window with that key (`windows[].key` in `koko state`, the window key's raw value). The window does not have to be in front. Neither command moves the keyboard focus, so the agent's terminal keeps it. Both use Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. `state.json` and `settings.json` do not change shape.

Two new core events:

- `sendWindow(WindowKey, to: WorkspaceID)` moves the window's membership the way the send hotkey moves the front window's, but with no focus step:
  - a window leaving a shown workspace for a hidden one is parked at its display's corner;
  - a window joining a workspace that a display shows is restored on that display, at its frame mapped onto it or at its seat's zone there. Membership follows the display (ADR-0010). This also holds for a parked window, which comes back on that display;
  - a window moving between two hidden workspaces changes membership only and stays parked;
  - during show all nothing is parked. A window sent to a hidden workspace stays shown until show all ends. A window sent to the workspace another display shows is still restored there;
  - the placement in the target is the target's seat for the window's app when it has one, otherwise a free placement at the window's frame (its shown frame, or its last shown frame when parked). The app's seat in the source follows as it does for the hotkey (`moveMember`, `reseat`);
  - a send to the workspace the window is already in changes nothing.
- `putWindowInZone(WindowKey, zone: Int)` snaps the window into zone n (1-based, layout order) of the workspace it belongs to, on the display that shows that workspace. It records the app's seat, as ⌃⌥⌘F-n does (OQ-12). It does nothing during show all, for a window left alone, or for a window whose workspace no display shows. A layout with fewer than n zones announces "No zone n", as the hotkey does.

Neither event emits `.focus` or `.activateKoko`, and neither changes `focusHistory`, `focusedDisplay` or any workspace's `lastFocused` (only `moveMember` clears the source's `lastFocused` when it names the sent member, as it does today).

`koko send <workspace> --window <key>` accepts every workspace selector from Issue 04, including `id:<n>` for an unnumbered workspace. Issue 05's "send needs a numbered workspace" refusal applies only without `--window`. `koko zone <n> --window <key>` acts on the window's own workspace, whichever display shows it.

The resolver checks, in this order:
1. Issue 04's busy check. The Engine's trust and ready checks run before the resolver (Issue 02).
2. The key is a tracked window, else `no_such_window`, with every tracked window key as a choice (decimal strings, ascending).
3. The window is not left alone, else `refused` with "window <key> is left alone".
4. For `send`: the workspace selector (`no_such_workspace` with choices, or `ambiguous`). Then, if the window is already a member of that workspace, no events, so the reply is `ok: true, changed: false`. Otherwise `[.sendWindow(key, to: id)]`.
5. For `zone`, in the core rule's order: show all on is `refused` with "show all is on". No display shows the window's workspace: `refused` with "workspace <selector> is not shown; switch to it first". The layout of that workspace on that display has fewer than n zones: `no_such_zone`, with choices `"1"`...`"k"` (empty with no layout). Otherwise `[.putWindowInZone(key, zone: n)]`.

A `zone` on a window already in zone n with its app seated there gives `changed: false`, because the revision key does not change. The event still goes through, so the window is restored to its zone frame if it had drifted.

The reply's `display` is the display that shows the window after the command, or null when the window ends up parked. For `send`, that is the display that shows the target workspace. If no display shows it, `display` is null in the normal and building views, and during show all it is the window's own display, because the window stays shown. For `zone`, it is the display that shows the window's workspace. The resolver works this out before the events run and returns it as the display it chose. This extends the spec's Reply rule, which gave null only to commands with no display. The spec's Reply bullet already names this case, and `docs/spec/cli.md`'s reply section must say it too, so the contract stays in one place.

Parser: `--window` takes a whole number of 1 or more. A missing value or a value that is not a number is a usage error (exit 2) before any connection. `--display` stays a usage error on `send` and `zone`, with or without `--window` (Issue 05). Without `--window`, `send` and `zone` behave exactly as Issue 05 left them.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Send.swift, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift, the command parser, request and resolver from Issues 01, 04 and 05 (KokoCore, find them by type name), Tests/KokoCoreTests/SendTests.swift, Tests/KokoCoreTests/PutInZoneTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, Tests/KokoPlatformTests/EngineRandomSequenceTests.swift, docs/spec/cli.md, docs/spec/send-and-hotkeys.md, docs/spec/zones-drag-and-snap.md, docs/decisions/open-questions.md

**Blocked by:** 05

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read the Contract section (Commands, Workspace selector, Window key, Zone number, Reply, Error codes and exit codes, Busy), Implementation Decisions (Displays, Focus, Verify gap) and Open questions (the OQ-12 and focus defaults).
- Owner questions, answered with their recommended defaults: placing by key records a seat (OQ-12); a window whose workspace no display shows is refused rather than placed in a layout nobody sees, and the agent switches first; neither command focuses anything. A different answer changes only this Issue.
- Line numbers are from main at e4cd69e. Issues 01-05 land before this one and add the command code (`CommandParser`, `CommandRequest`, `CommandResolver`, `CommandReply`, `Engine.perform`), so find it by name. Issue 05 may already have added a shared front-window guard (`frontWindow(on:)` or similar) to `WorkspaceState+Send.swift`; build on it.
- Blocked by 05 because both Issues change the parsing and resolving of the same `send` and `zone` commands.

What the core does today:
- `Event.putFrontWindowInZone(Int)` and `Event.sendFrontWindow(toNumber:)` are at `Sources/KokoCore/Events/Event.swift:34-37`. Add the two new cases next to them, with doc comments that say they come from the CLI and focus nothing. The exhaustive switch is `apply(_:)` in `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:37-131`, and the two hotkey cases are at `:85-88`. Both new events act only after launch, through the existing `isLaunched` gate in `handle`.
- `sendFrontWindow(toNumber:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-78`, with its doc comment at `:13-36`. The front-window guard is `:38-44`. It requires `.shown(frame)`, so the hotkey never sends a parked window. Target lookup and the same-workspace no-op are `:45-48`. The placement (mapped frame, or the seat via `seatedZone`, `WorkspaceState+Seats.swift:46-49`) and `moveMember` are `:50-61`. The hotkey-only step `workspaces[target].lastFocused = memberID` is `:62`. Restore or park, with the show-all exits, is `:63-74`. The focus step is `:75-77`.
- `moveMember` is at `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:44-56`. `owner(of:)` (the index of the workspace a window belongs to) is at `:94-96`. `isHidden` is at `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:39-41`. `parkingDisplay`, `frame(of:window:in:on:)` and `frame(_:mappedOnto:)` are at `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:231`, `:256` and `:278`.
- `putFrontWindowInZone(_:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:12-23`: show all returns `[]` (`:13`), a missing zone announces "No zone n" (`:14-15`), the front-window guard (`:16-20`), then `snap` and `focusShownMember` (`:21-22`). `snap(_:member:ofWorkspaceAt:to:on:recordsSeat:)` is at `:33-51` and records the seat by default. `zones(on:)` is at `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:184`. It gives the zones of the workspace shown on a display, and its count is k for the `no_such_zone` choices.

How to build it without drift:
- Factor the move out of `sendFrontWindow`. Lines `:50-61` and `:63-74` become one helper, for example `move(_ key: WindowKey, member: MemberID, from source: Int, to target: Int) -> [Effect]`. It returns the restore or park, or `[]` for membership only. It takes the window's frame from `.shown(frame)` or `.parked(lastShown)`. A parked window that stays hidden keeps `.parked(lastShown:)`. One sent to a shown workspace becomes `.shown` at the placed frame, with that display as its display.
- `sendFrontWindow` keeps its guard, its `lastFocused` step (`:62`), its show-all exits and its focus step, and calls the helper. `sendWindow` calls the helper alone. Keep the hotkey's effects and their order exactly as they are: `SendTests` is the guard.
- `putWindowInZone` finds the workspace with `owner(of:)` and the display with `desk.shown`, then calls `snap(..., recordsSeat: true)` and nothing after it. Share the "No zone n" check with `putFrontWindowInZone` so the two cannot drift.
- Put the resolver's checks next to the rules they mirror, as small functions on `WorkspaceState` (Issue 05's pattern), for example `zoneTarget(of key:) -> (index, display)?`.
- With no focus step, a window snapped into a zone that is not an accordion can stay behind the windows already stacked there, because nothing raises it. This is the cost of keeping the keyboard. Say so in `docs/spec/cli.md`. Raising without focusing is out of scope.
- If the sent window is the one with the keyboard (an agent sends its own terminal to a hidden workspace), it is parked and keeps the keyboard. That follows D5: no terminal protection.
- Invariants that must hold after each new event (`Sources/KokoCore/Workspace/Invariant.swift`): 2, every window in exactly one workspace (`:8-9`); 3, every member placed (`:10`); 4, shown exactly when its workspace is shown, on that display (`:12-17`); 5, show all parks nothing (`:18-19`); 6, frames and free placements on a known display; 12, seats in the layout (`:34-37`).
- If daily-workflow-gaps Issue 18 has merged (a seated app that opens elsewhere goes to its seat), add the test listed below. If not, leave it out and say so in Comments.

Random coverage:
- `Tests/KokoCoreTests/Support/RandomEvents.swift`: the header (`:1-21`) requires a branch for every new case. In `hotkeyPress` (`:175-209`), add a small chance of `.sendWindow(key, to:)` with a random tracked key, parked or shown, and a random workspace, and of `.putWindowInZone(key, zone:)` with a random key and a zone number that sometimes runs past the layout (`zoneNumber`, `:379`). Keep the draws on the `hotkeys` generator so the other branches' sequences change as little as possible.
- `Tests/KokoCoreTests/RandomSequenceTests.swift`: its switch over the event is exhaustive (the hotkey cases are at `:197-200` and `:233-234`). Add `windowSends` (a `.sendWindow` that moved a window to another workspace) and `windowZonePuts` (a `.putWindowInZone` that changed the arrangements). Add `#expect(windowSends > 0)` and `#expect(windowZonePuts > 0)` next to `:276` and `:294`, and add them to the doc comment above the test (`:30-53`).
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift`: the run feeds inputs through the Engine's entry points (`:5-11`). Add an input (for example `cliWindowCommand` in `Input`, `:15-32`, and a `Kind`, `:36-37`) that sends one of the two events through `engine.perform` with a `resolve` closure. That is Issue 02's entry point, the one Issue 07 uses for `createWorkspace`. If Issue 07 already added a CLI input, add these two events to it. Add it to the `expected` list in `EngineRandomSequenceTests` (around `:70-87`).
- This Issue edits `RandomEvents.swift` and `RandomSequenceTests.swift`, as daily-workflow-gaps Issues 18 and 19 do. Run it after those merge, or rebase on them. Issues 04, 07 and 08 edit the same files, and the relay runs them one at a time.

Docs:
- `docs/spec/cli.md`: in the reply section, extend the `display` rule: null also for `send --window` when the window ends up parked. In the `send` and `zone` sections, document `--window`: where the key comes from, the selectors, the refusals with their codes and reasons, no focus, the seat, `display` after the command (null when parked), the not-raised note above, and that agents should prefer this form to the front-window form. Add evidence lines naming the tests below.
- `docs/spec/send-and-hotkeys.md`: "Sending the front window" (`:98`) and "Putting the front window in a zone" (`:214`) each link to `cli.md`'s `--window` text. Under "Multiple displays" (`:245`), add a bullet: a send by key to the workspace another display shows restores the window there. Give its test status: core-tested on fixture A, Engine-tested on the main display.
- `docs/spec/zones-drag-and-snap.md`: "Dropping on a zone snaps the window" (`:23`) gains one sentence: `koko zone <n> --window <key>` snaps the same way and records the seat, with no focus. Add a link to `cli.md`.
- `docs/decisions/open-questions.md` OQ-12 (`:42-45`): add a dated line, "_Revised (owner, 2026-11-23, cli-evolution Issue 09):_ `koko zone <n> --window <key>` is a user intent like ⌃⌥⌘F-n: it records the zone placement and the app's seat. A send by key moves the membership and records no seat."

**Test first:**
- `SendTests."sendWindow from a shown workspace to a hidden one parks the window and produces no focus"`. The effects are exactly one `.park`, with no `.focus` and no `.activateKoko`. `focusHistory`, `focusedDisplay` and the target's `lastFocused` are unchanged.
- `SendTests."sendWindow on fixture A to the workspace the AW shows restores the window on the AW"`. A window of the MacBook's workspace gets one `.restore` at its frame mapped onto the AW2724HF. Its display becomes the AW, it is a member of the AW's workspace, and the focused display stays the same. Also check a parked window of a hidden workspace sent to the AW's workspace.
- `SendTests."sendWindow between hidden workspaces keeps the window parked"`. No effects, membership moved, visibility still `.parked(lastShown:)` with the same frame, and a free placement at that frame (or the target's seat when it seats the app).
- `SendTests."sendWindow during show all parks nothing and still restores on another display"` (`@Test(arguments:)`: hidden target, target shown on the other display).
- `SendTests."sendWindow to the window's own workspace, an unknown key or a left-alone window changes nothing"`.
- `PutInZoneTests."putWindowInZone snaps a window that is not in front, seats its app and focuses nothing"`. Use the `desk(front:)` helper (`PutInZoneTests.swift:24`) with another window as `lastFocused`. The placement matches what ⌃⌥⌘F-n gives that window, the seat is recorded, the effects are exactly one `.restore` at the zone frame, and `lastFocused` and `focusHistory` are unchanged.
- `PutInZoneTests."putWindowInZone leaves a left-alone window, a hidden workspace's window and show all alone"` (`@Test(arguments:)`, state unchanged and no effects).
- `PutInZoneTests."putWindowInZone on fixture A snaps a window of the AW's workspace into the AW's zone while focus stays on the MacBook"`.
- `PutInZoneTests."putWindowInZone past the layout says No zone n"`.
- `CommandParserTests."send and zone take --window with a key, and a missing or non-numeric key is a usage error"` (the transport closure is never called).
- `CommandResolverTests."an unknown key gives no such window with the tracked keys"` (choices ascending).
- `CommandResolverTests."a left-alone window is refused for send and zone"`.
- `CommandResolverTests."zone for a window in a hidden workspace is refused"` (reason names the workspace and says to switch first).
- `CommandResolverTests."zone with a key past the layout gives no such zone, and during show all is refused"`.
- `CommandResolverTests."send with a key reaches an unnumbered workspace by id and names the display the window ends on"` (display is the target's display, null for a hidden target, the window's own display during show all).
- `CommandResolverTests."send with a key to the window's own workspace answers changed false"`.
- `EngineRequestTests."koko zone with a window key restores that window at the zone's frame"`. Build the Engine from fakes as in `EngineHotkeyTests."⌃⌥⌘F2 restores the front window to zone 2's frame through the window system"` (`Tests/KokoPlatformTests/EngineHotkeyTests.swift:140-155`), with another window focused. The reply comes after the held `FakeRuntimeStateFile` write, with `changed: true` and the display key. `FakeWindowSystem.calls` ends with the restore at the zone frame and holds no `.focus` or `.activateKoko` after the request.
- `EngineRequestTests."koko send with a window key to a hidden workspace parks it and answers display null"`.
- Only if daily-workflow-gaps Issue 18 has merged: `SeatsTests."an app seated by putWindowInZone opens its next window in that seat"`.

- [ ] Test first (SW-20): every case named in Notes fails before the change and passes after.
- [ ] Guard (passes before and after): `SendTests`, `PutInZoneTests`, `SeatsTests`, `ShowAllTests` and `EngineHotkeyTests` pass unchanged. ⌃⌥⌘⇧N and ⌃⌥⌘F-n still move the focus as before, and `koko send`/`koko zone` without `--window` behave as Issue 05 left them.
- [ ] `windowSends` and `windowZonePuts` in `RandomSequenceTests` are above 0 for the three seeds. Every other guard counter stays above 0. The invariants hold at every step. `EngineRandomSequenceTests` sees the new input for its seeds.
- [ ] `docs/spec/cli.md` documents `--window` on `send` and `zone`. `docs/spec/send-and-hotkeys.md` and `docs/spec/zones-drag-and-snap.md` link to it. `docs/decisions/open-questions.md` OQ-12 records the answer for the CLI. All as listed in Notes.
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (arrangement A). Back up `settings.json` first and restore it byte for byte at the end, because `zone` records a seat. With Chrome open and not in front, take Chrome's key from `koko state`. `koko zone 2 --window <key>` snaps Chrome into zone 2 and the terminal keeps the keyboard. `koko send 4 --window <key> --json` moves it to workspace 4, with `display` null when workspace 4 is hidden. `koko zone 1 --window <key>` then exits 4 with "not shown". `koko zone 1 --window 999999` exits 3. Never close or quit Herdr or T3 Code.

## Comments
