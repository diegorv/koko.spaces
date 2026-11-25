# 01: Move hides instead of swapping, koko swap is the explicit swap, ⌃⌥⌘⇧→/⌃⌥⌘⇧← move

**Blocked by:** none

**Status:** resolved

- [x] `koko move-workspace` of a workspace shown on another display runs `moveWorkspaceToDisplay`: the destination's old workspace is hidden and never fills the display left; that display gets its preferred hidden workspace, else an empty hidden one that prefers no other display, else a minted one (rule steps 1-6 below), each pinned by a core test.
- [x] The guard refuses the same display twice and a `from` or `to` showing no workspace, with no change and no effects (parameterized test incl. lid closed).
- [x] After a move, `previous[to]` is the hidden workspace and `previous[from]` is unchanged; ⌃⌥⌘B on the destination brings the hidden workspace back (test), and the move-there-and-back test passes as written.
- [x] A move announces "<display name> now shows <workspace name>", with " (new)" when minted; the CLI reply's `messages` carry it in a real run and a dry run, and `workspace` is `added` when one was minted (Engine tests).
- [x] `koko swap <workspace> --display <display>` exists (parser, request encoding, resolver, Engine, help): shown elsewhere swaps, already there is `changed: false`, hidden is `refused` with the exact message, with and without `--dry-run`.
- [x] ⌃⌥⌘⇧→/⌃⌥⌘⇧← are the defaults of `moveWorkspaceToNextDisplay`/`...Previous` and run the move; nothing is bound to ⌃⌥⌘→/⌃⌥⌘←; a settings file without the two keys decodes to the ⇧ defaults.
- [x] The `koko move-workspace` and `koko swap` help paragraphs match the text in this Issue, and `KokoCommandTests` checks the help names `koko swap`.
- [x] The frame round-trip tests use `.swapShownWorkspaces`, the hotkey-result tests are rewritten for the move, and each changed test is listed in Comments with why.
- [x] Random sequences: a `displayMove` generator drawn from `escapes`, a `displayMoves` guard counter that fires, `.moveWorkspaceToDisplay` in the exhaustive switches, `CLICommand.swap` in the Engine run; seeds unchanged.
- [x] `EventLogLine` prints `moveWorkspaceToDisplay from <key> to <key>` (test).
- [x] Docs updated as listed under Docs: ADR-0014 (amending ADR-0010 and ADR-0011, headers marked), GLOSSARY, cli.md, README.md, displays.md, send-and-hotkeys.md, switching-and-show-all.md, future-candidates.md, skills/koko/SKILL.md, the comments named under The CLI, smoke displays.py and smoke.sh, the e2e driver.
- [x] `swift test` and the e2e `bun test` and `bun run typecheck` pass.

**What to build:** See `../spec.md` (owner decisions 2026-11-24). Issue 02 was merged into this one. Line numbers are from main at 776ef15; find code by the names given.

Names: the new event is `Event.moveWorkspaceToDisplay(from: DisplayID, to: DisplayID)` and the rule `WorkspaceState.moveWorkspaceToDisplay(from:to:)`, so it does not collide with `CommandRequest.moveWorkspace`. `Event.moveShownWorkspace(DisplayDirection)` (the hotkey) and `Event.swapShownWorkspaces(from:to:)` (now only `koko swap`) keep their names.

## The move rule (core)

In `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift`, beside `swapShownWorkspaces`:

1. `from == to`, or either `desk.shown[from]` or `desk.shown[to]` is nil (a display not connected included, invariant 1): no change, no effects. Same guard as `swapShownWorkspaces`.
2. `moved = desk.shown[from]`, `arriving = desk.shown[to]`. End the modes as a switch and a swap do: `desk.view = .normal`, `desk.buildDisplay = nil`, `namePrompt = nil`, `desktopClickDisplay = nil`.
3. `desk.shown[to] = moved`; `desk.previous[to] = arriving`.
4. `desk.shown[from]` becomes the first of, never `arriving`:
   a. `lowestHiddenWorkspace(where: { $0.id != arriving && $0.number.flatMap { preferredDisplays[$0] } == from })`;
   b. `lowestHiddenWorkspace(where: { $0.id != arriving && $0.members.isEmpty && preferred($0) is nil or from or not connected })`;
   c. `mintWorkspace()` (`WorkspaceState+Switch.swift`): lowest free number 1-9, else unnumbered ("Workspace 10" and up); no name prompt, no build mode.
   `desk.previous[from]` is not touched.
5. `focusedDisplay = to`. Effects: `reassertEveryDisplay()` (parks `arriving`'s windows, restores the workspace now on `from`) + `focusEffect(on: to)` + `.announce("<from display name> now shows <workspace name>")`, with ` (new)` appended when step 4c minted it. The announce is the HUD for the hotkey and, through `Engine.answer`'s `announced`, a line in the CLI reply's `messages`, dry run included.
6. `returning` is not touched. Placements are not rewritten.

## Hotkeys

- `moveShownWorkspace(_ direction:)` calls `moveWorkspaceToDisplay(from: source, to: destination)` instead of `swapShownWorkspaces`. Order, wrap and "No other display" unchanged.
- `HotkeySettings` (`Sources/KokoCore/Hotkeys/HotkeySettings.swift`): `moveWorkspaceToNextDisplay` defaults to ⌃⌥⌘⇧→, `moveWorkspaceToPreviousDisplay` to ⌃⌥⌘⇧←; their doc comments and the init's doc say "move", not "swap". Nothing is bound to ⌃⌥⌘→/⌃⌥⌘← (Issue 03). `HotkeySettings.problem`: check ⌃⌥⌘⇧→ does not collide with the send family (digits only).
- `HotkeyRow` titles stay "Move workspace to next/previous display".
- `settings.json` keeps its schema; the owner resets hotkeys on install (spec). Add a `SettingsCodecTests` case: a file without the two keys decodes to the ⇧ defaults.

## The CLI

- `CommandResolver.resolveMoveWorkspace`: the "another display shows it" branch returns `.moveWorkspaceToDisplay(from: source, to: display)`. Already there: no events. Hidden: `.switchTo(id, display:)` as today. Reply: `display` the named display, `focusOnly` false, `changed` true whenever `shown` changes (dry run included), `workspace` set to `.added` when a workspace was minted (through a `refine`, as `koko new` in `Engine+ReadModel.swift`), `messages` the announce line.
- New `koko swap <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]`: `CommandParser.parseSwap` (as `parseMoveWorkspace`, `--display` required), `CommandRequest.swap` and `Command.swap = "swap"` with its encoding, `CommandResolver.resolveSwap`, the case in `Engine+ReadModel.swift` `reply(to:app:)`.
  - Another display shows it: `.swapShownWorkspaces(from: that, to: display)`. Already there: no events, `changed: false`. Hidden: `refused` (exit 4), message `"workspace \(workspace.name) is not shown on any display; use koko move-workspace"`, with or without `--dry-run`. Unknown workspace/display: the same codes and choices as `move-workspace`. Reply `display` the named display, `focusOnly` false.
- Help (`Sources/KokoCore/ReadModel/KokoCommand.swift`): usage line `koko swap <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]` after `move-workspace`'s. Replace the move-workspace paragraph (:73-80) with:

  ```
  koko move-workspace puts a workspace on a display; --display is required,
  even with --dry-run, and focused is accepted. The workspace that display
  showed is hidden. When another display showed the workspace, that display
  then shows the lowest-numbered hidden workspace that prefers it (koko
  prefer), else an empty one, else a new one, and the reply's messages say
  which. When no display shows it, the display switches to it, as koko switch
  does. Both move the keyboard to that display's front window. When the
  display already shows it, nothing changes and the reply says changed false.
  The reply's display is the display named, and focusOnly is false. It takes
  --dry-run, --if-rev and --json as koko switch does.

  koko swap puts a workspace on a display and the workspace that display
  showed on the display it left; --display is required. A workspace no display
  shows is refused: use koko move-workspace. It takes --dry-run, --if-rev and
  --json as koko switch does.
  ```

- Comments the change makes wrong: `WorkspaceState+Switch.swift:57` (`display(otherThan:showing:)`), `WorkspaceState+MoveWorkspace.swift` (both doc comments: the hotkey moves; `swapShownWorkspaces` is the body of `koko swap`), `Event.swift` (`moveShownWorkspace`, `swapShownWorkspaces`), `CommandResolver.swift:77-83`, `CommandRequest.swift:13`, `HotkeySettings.swift:40-47`.
- `WorkspaceState+Handle.swift`: `case .moveWorkspaceToDisplay`. `EventLogLine.swift`: `moveWorkspaceToDisplay from <key> to <key>`, not a switch (`isSwitch` false).

## Tests first

Core, `Tests/KokoCoreTests/MoveWorkspaceTests.swift` (fixture A unless said):
- MacBook 3, AW 1, no preferences, 5 empty and hidden: move 3 to the AW → AW 3, MacBook 5, 1 hidden and its windows parked, `previous[AW] == 1`, `previous[MacBook]` unchanged, the AW focused with 3's front member, announce "<MacBook name> now shows Workspace 5". Then ⌃⌥⌘B on the AW shows 1.
- 2 hidden and prefers the MacBook → MacBook 2. 2 and 4 both prefer it → 2.
- 1 prefers the MacBook → MacBook still does not show 1 (it stays hidden); the next rule picks.
- 1 is empty and the lowest empty → not picked; 5 is.
- An empty hidden 6 that prefers the AW → not picked; an empty hidden 6 that prefers a display not connected → picked.
- No empty hidden workspace → a new workspace with the lowest free number, no name prompt, announce ends " (new)". All nine numbers taken → an unnumbered "Workspace 10".
- Move 3 to the AW and back (5 the only empty hidden workspace): after the first move AW 3, MacBook 5, `previous[AW] == 1`. The move back has `arriving == 5`, which step 4 skips, so: MacBook 3, `previous[MacBook] == 5`, the AW shows a new workspace 6 (announce ends " (new)"), `previous[AW]` still 1, and ⌃⌥⌘B on the AW shows 1.
- Moving an empty workspace → `.activateKoko`, the AW focused.
- A minimized member of 3 at the move, restored later → restored on the AW.
- Three displays: a hidden 2 preferring the third display is not picked for the MacBook; the third is untouched; a move to the third display works.
- Show all, then move: show all ends and the hidden workspaces' windows are parked. ⌃⌥⌘N on the MacBook (name prompt open for the new workspace), then move 1 from the AW to the MacBook: prompt closed, build mode off, the new workspace keeps its default name and is hidden, MacBook 1, and the AW shows its pick by rule 4.
- Guard: (macBook, macBook), (macBook, gone), (gone, external), and lid closed (external, external): nothing changes, as the swap's parameterized test.
- Hotkey: ⌃⌥⌘⇧→ (`.moveShownWorkspace(.next)`) gives the same state and effects as `.moveWorkspaceToDisplay` to the next display; one display announces "No other display".
- The existing hotkey tests that exercise frame round trips (MoveWorkspaceTests lines 86-330 that press next then previous, `OtherAppMovesTests` :299-348, `ZoneSizeReportTests` :379-391) test frame mapping across displays, which a swap still exercises: switch them to `.swapShownWorkspaces(from:to:)` so they keep testing that, and say so in Comments. Tests whose point is the hotkey's result (e.g. ":147 with focus on the AW, ⌃⌥⌘→ moves the AW's workspace…", ":161 fixture B", ":374 from show all… swaps", ":408 previous and returning alone") are rewritten for the move. List each in Comments.

Resolver, parser, request, help (`CommandResolverTests`, `CommandParserTests`, `CommandRequestTests`, `KokoCommandTests`):
- `CommandResolverTests` :177-206: the shown-elsewhere rows expect `.moveWorkspaceToDisplay`.
- `swap`: shown elsewhere → `.swapShownWorkspaces`; already there → no events; hidden (`id:4` unnumbered too) → `refused` with the exact message; unknown workspace or display → the `move-workspace` codes and choices; `--display` required; `--help` without the app; the help names `koko swap`.

Engine (`EngineRequestTests`):
- `:964` (move-workspace swaps) becomes the `koko swap` test, unchanged expectations.
- New move test on `swapEngine()`: move 2 to the main display → shown [MacBook: 2, AW: 3 (minted)], window 11 parked, TextEdit 21 restored and focused, `changed: true`, revision +1, `workspace` added, `messages` the announce. A dry run of each: same reply, nothing moves.

Settings and hotkeys: `HotkeySettingsTests."the default bindings are today's table"`, `HotkeyBindingTests`, `EngineHotkeyTests` (`everyHotkey`, ⌃⌥⌘⇧→ to the move), `SettingsCodecTests`.

Random sequences:
- `Support/RandomEvents.swift`: a `displayMove(_:)` generator drawn from `escapes` with the same mix as `displaySwap` (same display, gone on either side, two connected). Do not draw from the main RNG: it would shift the seeded sequences (1, 42, 20_261_117).
- `RandomSequenceTests`: a `displayMoves` counter (predicate: `after.shown[to] == before.shown[from]` and `after.shown[from]` was hidden in `before` or is new), added to the guard and the doc comment; `.moveWorkspaceToDisplay` in the exhaustive switches (~:311, ~:541). Keep `displaySwaps`, now documented as `koko swap`. If a guard drops to zero, tune the probability, never the seeds.
- `Support/RandomEngineRun.swift` / `EngineRandomSequenceTests`: `CLICommand.swap` sending `koko swap`, with its coverage entry.

## Docs

- New `docs/adr/0014-move-hides-swap-is-explicit.md`: amends ADR-0010 and ADR-0011 (a move reads the preferred display to fill the display it left; it never moves a shown workspace); add "Amended by ADR-0014" to both headers. Cite cli-evolution Issue 15 / owner answer 8 and daily-workflow-gaps Issue 02 as replaced. Add a dated Comment to both of those Issues pointing here.
- `GLOSSARY.md`: Workspace move (CLI and ⌃⌥⌘⇧ arrows), new Workspace swap, Preferred display (second reader), Bindings table entry.
- `docs/spec/cli.md`: intro (:3), the command table row and a new `swap` row, `koko move-workspace` (case 3, `changed`, evidence), a new `koko swap` section, the exit-code table, Busy states, Help and --version, the skill paragraph, the `--display` bullet, the `prefer` section (:542), the multi-display list (:712). `docs/spec/README.md`: the CLI row and counts.
- `docs/spec/displays.md`: "Moving the shown workspace to the next display" (:61, :63) rewritten for the move and ⌃⌥⌘⇧; "A hidden workspace may prefer a display" (:69) and its bullet (:260); the "Multiple displays" bullet (:288).
- `docs/spec/send-and-hotkeys.md`: the table rows (:24-25), the defaults (:36), :254. `docs/spec/switching-and-show-all.md`: :82, :219, and the preferred-display lines (:40, :239) if they claim one reader.
- `docs/decisions/future-candidates.md:90`.
- `skills/koko/SKILL.md`: the commands list (move hides; swap exchanges; pass both workspace and display), the rules (:58), `prefer` (:48), the worked example; a note that the reply's `messages` say what the source display now shows, and that `--if-rev` does not guard preferred displays.
- `scripts/smoke/displays.py` (`move_the_shown_workspace`: press ⌃⌥⌘⇧→ = key 124 with shift, expect a move and the announce, then ⌃⌥⌘B on the destination to get the hidden workspace back) and its line in `scripts/smoke.sh:16`.
- `e2e/src/drivers/koko.ts`: `swap` in `contractCommands` and `displayScoped`, a `swap(ws, display)` method, and the display-scoped loop in `koko.test.ts`. `e2e/src/fixtures/events.ts` and `events.test.ts` need no change (the swap log line is the same).

## Hand check (owner's Mac, arrangement A, after Restore defaults)

1. MacBook 3, AW 1: `koko move-workspace 3 --display <AW> --json` → AW 3, MacBook an empty or preferred workspace named in `messages`, 1 hidden. ⌃⌥⌘B on the AW → 1 back on the AW.
2. `koko swap 3 --display <MacBook> --json` with 3 on the AW → the two displays exchange.
3. ⌃⌥⌘⇧→ from the MacBook → its workspace on the AW, HUD names what the MacBook shows. ⌃⌥⌘→ does nothing.
Not done yet.

## Comments

### Build (2026-11-24): tests changed and why

Frame round trips, switched to `.swapShownWorkspaces(from:to:)` because they test frame mapping across displays, which only a swap still exercises (a move hides the destination's workspace, so there is no round trip):
- `MoveWorkspaceTests`: "swapping the MacBook with the AW maps each free frame…" (was "⌃⌥⌘→ from the MacBook swaps…"), "a second swap puts each workspace back…" (was "a second move…", parameterized by direction; the swap back is from the AW to the MacBook, which both directions sent), "a zoned workspace lands in the halves…", "in fixture B with the bar, … after a swap there and back, three times" (was "after ⌃⌥⌘→ and ⌃⌥⌘←"), "a free window the user resizes on the MacBook after a swap…" (was "after ⌃⌥⌘→").
- `OtherAppMovesTests`: "a frame macOS answers koko's swap with does not become the placement, so the swap back puts the window back", "a free window another app moved comes back at its new frame after a swap there and back", "a window whose app widens it after the swap back puts it on the AW2724HF comes back at that width" (were named after ⌃⌥⌘→ and ⌃⌥⌘←).
- `ZoneSizeReportTests`: "on fixture A, a zoned workspace swapped onto the MacBook shows…" (was "moved to").

Rewritten for the move, since their point is the hotkey's result:
- `MoveWorkspaceTests`: "with focus on the AW, ⌃⌥⌘⇧→ moves the AW's workspace to the MacBook and announces the AW by its key when it has no name" (:147), "in fixture B, ⌃⌥⌘⇧→ from the AW moves its workspace to the MacBook and hides the MacBook's" (:161), "from show all a move ends it and parks the hidden workspaces' windows" (:374), "a move sets the destination's previous and leaves the source's previous and returning alone" (:408), "with three displays, ⌃⌥⌘⇧→ moves … and ⌃⌥⌘⇧← to the right display…", "moving an empty workspace to the AW activates koko…" (was the AW's empty workspace to the MacBook), "moving 1 to the MacBook with the name prompt open there…" (was "a move in build mode with the name prompt open…"), "a member minimized at the move…" (the minted workspace is left out of the members comparison by reading them after the move), and "⌃⌥⌘⇧→ and ⌃⌥⌘⇧← give the same state and effects as a move…" (was the swap against the hotkey).
- `EngineHotkeyTests`: "on arrangement A, ⌃⌥⌘⇧→ writes the moved desk before the restores…" (was the swap; the focus is checked as the last focus call, since TextEdit's park runs in its own lane), and `everyHotkey` holds ⌃⌥⌘⇧→/⌃⌥⌘⇧←.
- `EngineRequestTests`: "koko move-workspace swaps…" became "koko swap swaps…" with its expectations unchanged, and the dry run likewise; the move tests are new.
- `CommandResolverTests`: the move-workspace rows expect `.moveWorkspaceToDisplay`; the unknown-selector test checks `resolveSwap` too.
- Default-hotkey strings moved to ⌃⌥⌘⇧: `HotkeySettingsTests`, `HotkeyBindingTests`, `HotkeyRowTests` (the duplicate messages), `SettingsWindowModelTests`, `SettingsCodecTests`.
- `RandomSequenceTests`: `workspaceMoves` (the hotkey) counts by the move predicate, since the hotkey no longer swaps.
- e2e `run.test.ts`: one more help probe (`koko swap --help`), so 42 spawns and "41 spawned".

Defaults taken: display names come from `Display.name` (`NSScreen.localizedName`, not saved); with no name the announce uses the display's key. `docs/manual-checks.md`'s T3 Code round trip now uses `koko swap`, since ⌃⌥⌘⇧→ no longer comes back.

2026-11-24, branch `issue/01-move-hides-swap-is-explicit`: delivered. Move hides the destination's workspace (`moveWorkspaceToDisplay`), `koko swap` is the explicit swap, ⌃⌥⌘⇧→/⌃⌥⌘⇧← move; docs and ADR-0014. Review round 1 APPROVED (fixes: `EventLogLine.kind` comment names the move, `swap` added to the SKILL.md `--display` list; smoke announce left to the hand check). Review round 2 APPROVED, no findings. Full suite at a595cc4 exit=0: swift test 1149 tests in 80 suites passed; e2e bun test 303 pass, 1 skip, 0 fail; bun run typecheck passed.
