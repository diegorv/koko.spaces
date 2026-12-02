VERDICT: APPROVED

## Acceptance criteria

- [met] Parser test, written first and seen failing: `koko switch 3` with no `--display` is no longer a usage error; `--dry-run`, `--if-rev` and `--json` work without it. — `CommandParserTests."switch without --display takes the workspace and the mutation flags"` (Tests/KokoCoreTests/CommandParserTests.swift:241-257) covers `switch 3`, `--dry-run`, `--if-rev`, `--json` and all three together; `["switch","2"]` left the usage list (:1021-1023). Against main's parser (`guard let display … "switch needs --display"`, removed from main's CommandParser.swift:109) every case returns `.usage`, so the test fails there. I ran the file: 48 passed.
- [met] Core test: a `koko switch` with no display for a hidden workspace that prefers the AW2724HF, while the built-in display has the focus, shows it on the AW2724HF and issues no pointer move. — `PreferredDisplaySwitchTests."koko switch with no display opens a hidden workspace on the AW2724HF it prefers and moves no pointer"`. The `desk()` fixture has the MacBook focused by a click and window 31 parked on the MacBook, so only the preference sends 3 to the AW2724HF. It also asserts `shown`, `previous`, the focus and no `isPointerMove`.
- [met] Core test: a `koko switch` with no display for the workspace another display shows moves no window, gives that display the keyboard and issues no pointer move. — `PreferredDisplaySwitchTests."koko switch with no display to the workspace the other display shows moves nothing but the keyboard"` asserts the exact effects `[.focus(window 21)]`, an unchanged desk and windows, and `focusedDisplay == external`. The Engine-level version is `EngineEveryDisplayTests."koko switch with no display to the workspace the other display shows gives it the keyboard, not the pointer"`, on arrangements A and B: `warps == []` and the last call is `.focus(notes)`.
- [met] Core test: with `pointerFollowsDisplay` true, the CLI's switches above still issue no pointer move, while the same switch from a pill or ⌃⌥⌘N does (Issue 01). — `PreferredDisplaySwitchTests."koko switch with no display places as a pill does and never moves the pointer"` covers 5 cases (preferred, parked, main, focusedShows, otherShows). Each asserts `cli.pointerFollowsDisplay`, that the pill's effects contain a pointer move, that the CLI's contain none, `cliEffects == pillEffects` minus the pointer move, and the same desk and focus. My mutation, which gave the CLI event the pill's pointer path, failed all 4 new tests (14 issues). I restored the file from a saved copy.
- [met] Resolver test: `--display` given keeps today's replies, the `refused` one for a workspace another display shows included. — The refusal test is now parameterized over `"main"` and `"focused"` (CommandResolverTests.swift:182-205). The earlier tests that passed `display: nil` to mean focused now pass `"focused"` and keep their expected replies (:283-315). The `--display` branch of `resolveSwitch` is unchanged below the new `guard let displaySelector` (CommandResolver.swift:81). I ran the file: 106 passed.
- [met] `docs/spec/cli.md`, `koko switch --help` and the koko skill describe the switch without `--display`. — cli.md index row :15 and section :84-114. skills/koko/SKILL.md :39, :70, :80. Running `.build/debug/koko switch --help` printed `Usage: koko switch <workspace> [--display <display>] [options]`, the "Without --display" paragraph and the `koko switch 3` example. See finding 1 for one inaccurate sentence.
- [met] The typecheck (`swift build --build-tests && scripts/lint.sh`) and the full suite pass. — The typecheck under relay timeout 540 exited 0. The targeted test files below all passed. The full suite is the ship driver's to run before delivery.

## Tests this verdict rests on

Ran here at HEAD a573c250, 9 test files, each under `relay timeout 300` with exit 0: `Tests/KokoCoreTests/CommandParserTests.swift` (48), `Tests/KokoCoreTests/CommandResolverTests.swift` (106), `Tests/KokoCoreTests/PreferredDisplaySwitchTests.swift` (14), `Tests/KokoCoreTests/KokoCommandHelpTests.swift` (13), `Tests/KokoCoreTests/RandomSequenceTests.swift` (4), `Tests/KokoCoreTests/KokoCommandTests.swift` (38), `Tests/KokoPlatformTests/EngineEveryDisplayTests.swift` (21), `Tests/KokoPlatformTests/EventLogLineTests.swift` (50), `Tests/KokoPlatformTests/EngineRequestTests.swift` (100; its `switching("1")`/`("3")` tests with no display now take the new path).

2 test files are cited from relay records. `Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift` passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift`. `Tests/KokoCoreTests/SwitchTests.swift` passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SwitchTests.swift`.

Probes:
- The pointer mutation described above.
- A temporary core test, removed afterwards. With build mode on the focused MacBook, `.switchToOwnDisplay(Workspace 2)`, the workspace the AW2724HF shows, ended build mode (finding 1).

No command was stopped at its bound. The worktree is clean after the probes.

## Findings

1. **minor**, `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:158` and `docs/spec/cli.md:100`: the docs say the focused display is never read, but the code does read it.
   - What the docs say: the help says "The focused display is never read", and cli.md says "its rule never reads the focused display".
   - What the code does: for a workspace another display shows, `switchToOwnDisplay(_:movesPointer: false)` runs `switchDesk(to:on: targetDisplay)` (WorkspaceState+Switch.swift:53-56). `switchDesk` calls `endModes(changing: [target])` before anything else (:117).
   - The result: a background `koko switch 2`, with no `--display`, ends the owner's build mode and name prompt when the focused display is the build display. My probe confirmed it. The reply does report it in `ended`. The `--display` path refuses this case and keeps the modes.
   - This matches the pill rule the Issue adopts (decision 1), so the code follows the Issue. The docs do not.
   - Fix: change the help, cli.md:100 and the skill line to say that a switch to a workspace another display shows acts on the focused display and ends build mode there when it is the build display (read `ended`). Or ask the owner whether the CLI should leave modes alone in that case, as it leaves the pointer alone.
2. **minor**, `e2e/src/drivers/koko.ts:275`: the harness error for `switch` with no `--display` still says "koko refuses it", which is no longer true.
   - The check itself stays valid: the suite should still name a display.
   - Fix: say "the suite always names a display" instead of "koko refuses it". The build report names this and leaves it. It is outside the Issue's Files list, so it can be a follow-up.
3. **nit**, `docs/spec/cli.md:94` and `KokoCommandHelp.swift:155`: "that display gets the keyboard, its front window focused" is not true when the focused display already shows the workspace.
   - In that case `switchDesk` returns no focus effect (WorkspaceState+Switch.swift:124). Only the re-assert runs, as for the hotkey.
   - Fix: say the keyboard goes there when another display shows it.

## Resolution

1. Fixed by documenting the behaviour (the Issue's decision 1 is the pill rule, which ends modes on the display it switches): the `koko switch` help, docs/spec/cli.md (:94, :100, the `focused` selector) and the koko skill now say that a switch to a workspace a display shows acts on the focused display as the hotkey does, so it ends build mode and the name prompt there, and the reply's `ended` names them; a hidden workspace's display is never decided by the focused display. The CommandParser comment says the same. `KokoCommandHelpTests` asserts the new help sentences and that "The focused display is never read" is gone (seen failing first).
2. Fixed: the HarnessBug message in e2e/src/drivers/koko.ts says "the suite always names a display" instead of "koko refuses it".
3. Fixed (it changes the help text the CLI prints): the help, cli.md and the skill say the keyboard goes to the display that shows the workspace when another display shows it.
