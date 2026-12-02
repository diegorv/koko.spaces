# 01: A pill or ⌃⌥⌘N shows a hidden workspace on its own display, and the pointer follows

**What to build:** a sketchybar pill or a ⌃⌥⌘N digit hotkey never shows a workspace on the display whose bar was clicked or that has the keyboard. A hidden workspace is shown on its own display: its preferred display, else the display it is parked on, else the main display. After the switch the mouse pointer is on the display that shows workspace N.

Owner, 2026-12-01: with the AW2724HF showing workspace 2 and the built-in display showing workspace 5, clicking pill 5 moves the pointer to the built-in display (pointer-follows-display Issue 01, ddef7ff2). The next click lands on the built-in display's bar, so clicking pill 3 there shows workspace 3, which prefers the AW2724HF and is parked there, on the built-in display.

Today's rule, unchanged since 2026-11-22..25 and not touched by ddef7ff2: a pill sends `koko://switch?number=N` with no display, and a ⌃⌥⌘N hotkey sends the same `.switchToNumber(N, display: nil)` event. Such a switch acts on `targetDisplay` (`focusedDisplay ?? main`, `WorkspaceState+Handle.swift:99-102`, `WorkspaceState.swift:203`). Every left mouse-down, a click on a sketchybar bar included, makes the display under it the focused display (`Drag/WorkspaceState+Pointer.swift:13-16`). A hidden target is then shown on that display (`WorkspaceState+Switch.swift:74-79`). No switch reads the workspace's preferred display or where its windows are parked (ADR-0011: "Switches … never read it").

Proven on the owner's Mac on 2026-12-01 (events log lines after 1677): pill 3 clicked on the built-in display's bar showed hidden workspace 3 on the built-in display (`#3400`). The same pill clicked on the AW2724HF's bar, with no pointer move before it, showed it on the AW2724HF (`#3414`). A `koko://switch` with no click opened a hidden workspace on the focused display while the pointer sat on the other one, and the pointer did not move (`#3421`).

## Decisions (owner, 2026-12-01, by survey)

1. **Scope.** Switches that pick a workspace by number and name no display: sketchybar pills (`koko://switch?number=N`) and the ⌃⌥⌘1–9 hotkeys, which share one event. `koko switch` without `--display` is Issue 02. Menu rows, ⌃⌥⌘B, ⌘Tab, a Dock click, a window that comes back by itself, ⌃⌥⌘⇧←/→, `koko switch --display` and a URL with `display=` keep today's behaviour.
2. **A workspace's own display**, in this order:
   1. its preferred display: the connected display with the slot the active profile gives its number;
   2. else the display its most recently used window is parked on (`Workspace.lastFocused`'s window);
   3. else, with no such window or one koko does not know (never focused, or after a reboot), the main display (macOS's display with the menu bar).
3. **Shown somewhere.** A workspace that a display already shows stays where it is; nothing moves, and that display gets the keyboard (today's rule).
4. **Hidden.** A hidden workspace is shown on its own display, in place of what that display showed, which becomes that display's previous workspace. The display that was clicked or had the keyboard is never read.
5. **The pointer.** After such a switch the pointer is on the display that shows workspace N, in every case above, even when the switch keeps the focused display. It lands where Issue 01 puts it: the centre of the window that has the keyboard on that display, else the centre of the display's visible frame. A pointer already on that display stays. `pointerFollowsDisplay` set to `false` turns every one of these moves off. A drag in progress keeps the pointer, as today.
6. **Build mode.** A switch that shows a workspace on display Y ends Y's build mode and closes its name prompt, as any switch of Y does.
7. **Records.** A new ADR states the rule and why. ADR-0010 and ADR-0011 each get a note pointing to it, and GLOSSARY.md stops listing "home display" under _Avoid_ as far as the new ADR needs.

## Notes

- The parked display can be stale: an unplug rewrites the windows of the gone display to the main display (`WorkspaceState+DisplayChange.swift:128-131`), and a workspace shown on the wrong display parks there afterwards. The preferred display comes first for that reason.
- Lines that become false (as of 451ebbad; discovery re-checks them): ADR-0010:17, :19, :46; ADR-0011:12, :14, :28; GLOSSARY.md:158-159; `docs/spec/switching-and-show-all.md`:3, :34, :76 ("Only this switch moves the pointer"), :151; `docs/spec/displays.md`:3, :105, :334, :337; `docs/spec/bar-bridge.md`:103, whose "dotfiles follow-up" (pills sending their own bar's `display=`) is dropped, because a named display is never steered; `skills/koko/SKILL.md`:61, :76; manual check 24.
- Tests expected to change (from reading, not run): in `Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift`, the cases at :163, :276, :369, :408, :444 and :471, and the helper at :520-533, which switches to 3 with no display; their fixture parks hidden workspace 3 on the MacBook. `Tests/KokoPlatformTests/EngineEveryDisplayTests.swift:315` ("a mouse-down on the other display then a switch URL without a display switches that display") pins the old rule: its empty hidden workspace now opens on the main display.
- This is Issue 11 of cli-agent-session-gaps (`.scratch/outdated/`, closed 2026-11-28 when that feature was archived), with a parked-display step added. Its ⌘Tab extension is out of scope here, because an `activated` event cannot tell the owner's ⌘Tab from a background app's focus change or koko's own switch-back (`docs/spec/switching-and-show-all.md:269`).

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift, Sources/KokoCore/Workspace/WorkspaceState.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/EngineEveryDisplayTests.swift, e2e/, docs/adr/, GLOSSARY.md, docs/spec/switching-and-show-all.md, docs/spec/displays.md, docs/spec/bar-bridge.md, docs/manual-checks.md, skills/koko/SKILL.md

**Blocked by:** none

**Status:** resolved

Multi-display status: the whole behaviour exists only with two or more displays. The bug was reproduced by hand on the AW2724HF and the built-in display on 2026-12-01; the fix has not been hand-checked.

- [x] The new ADR exists, states decisions 1 to 6 and why, and ADR-0010 and ADR-0011 point to it; GLOSSARY.md agrees with it. Written before the code.
- [x] Core test, written first and seen failing: the AW2724HF shows workspace 2, the built-in display shows workspace 5 and has the focus, and hidden workspace 3 prefers the AW2724HF's slot. `.switchToNumber(3, display: nil)` shows 3 on the AW2724HF, the built-in display keeps 5, the AW2724HF's previous workspace is 2, the AW2724HF becomes the focused display, and the effects end with a pointer move onto the AW2724HF.
- [x] Core test: a hidden workspace with no connected preferred display is shown on the display its most recently used window is parked on, even when the other display has the focus.
- [x] Core test: a hidden workspace with no connected preferred display and no known most recently used window (empty, or never focused) is shown on the main display, even when the other display has the focus.
- [x] Core test: a switch to the workspace the focused display already shows issues a pointer move onto that display and changes nothing else; a switch to the workspace another display shows keeps today's focus and pointer move.
- [x] Core test: with `pointerFollowsDisplay` false, none of the switches above issues a pointer move, and placement is the same.
- [x] Core test: a named display is never steered: `.switchToNumber(3, display: builtIn)` shows 3 on the built-in display.
- [x] Core test: menu rows (`.switchTo` with no display), ⌃⌥⌘B and a branch-4 activation keep today's placement and issue no new pointer move.
- [x] Core test: when the display a hidden workspace is shown on is in build mode, the switch ends build mode there.
- [x] Engine test: a mouse-down on the built-in display, then `koko://switch?number=3` with no display, for a hidden workspace 3 that prefers the AW2724HF, shows 3 on the AW2724HF; `EngineEveryDisplayTests.swift:315` expects the main display.
- [x] Discovery checks whether e2e scenario displays-01 expects a no-display switch to open a hidden workspace on the focused display; if it does, the scenario follows the new rule.
- [x] The specs, the koko skill and manual check 24 describe the new rule; the bar-bridge `display=` follow-up is removed.
- [x] The typecheck (`swift build --build-tests && scripts/lint.sh`) and the full suite pass.

E2E: displays-01, zones-01

Hand check: 24 in `docs/manual-checks.md`, which this Issue updates to the steps below.

## Manual checks

- Setup: profile `home` (1–4 prefer the AW2724HF, 5 the built-in display), `pointerFollowsDisplay` true. The AW2724HF shows 2, the built-in display shows 5, workspaces 1, 3 and 4 hidden, the pointer on the AW2724HF.
- Click pill 5 on the AW2724HF's bar: nothing moves; the pointer goes to the built-in display.
- Click pill 3 on the built-in display's bar: the AW2724HF shows 3 in place of 2, the built-in display keeps 5, the pointer goes to the AW2724HF.
- Click pill 4 on the AW2724HF's bar: the AW2724HF shows 4; the pointer stays on the AW2724HF.
- Click a window on the built-in display, leave the pointer there and press ⌃⌥⌘2: the AW2724HF shows 2 and the pointer goes there.
- With the pointer on the built-in display and the keyboard on the AW2724HF, press ⌃⌥⌘2: nothing moves and the pointer goes to the AW2724HF.
- Create an empty workspace with no preference from the built-in display, switch away, then click its pill on the built-in display's bar: it opens on the main display (the AW2724HF) and the pointer goes there.
- Set `pointerFollowsDisplay` to `false`, hide 3 and click pill 3 on the built-in display's bar: the AW2724HF shows 3 and the pointer stays on the built-in display.

## Comments

- 2026-12-01: opened from the investigation of pills bringing workspaces to the clicked monitor: a hand test on the owner's Mac and a read-only workflow (16 agents; ddef7ff2's diff, the events log, the code path and the sketchybar source). The owner answered the behaviour questions in surveys, cut the scope to pills and digit hotkeys, then set the order preferred, parked, main display.

- 2026-12-01, branch `issue/01-a-hidden-workspace-opens-on-its-preferred-display`: docs(preferred-display-switch): Issue 01 discovery; docs(adr): a number switch shows a hidden workspace on its own display; feat(core): a pill or ⌃⌥⌘N shows a hidden workspace on its own display; test(core): pin the menu row and named-display switches the number rule no longer covers; test(engine): a number switch with no display shows a hidden workspace on its own display; test(e2e): displays-01 names the display for Call and goes back to Dev by ⌃⌥⌘B; docs: specs, koko skill and manual check 24 describe the number switch rule; style: swift format the number switch tests; docs(preferred-display-switch): Issue 01 discovery matches the build; docs(preferred-display-switch): Issue 01 review; test(e2e): zones-01 shows Web on the laptop by koko switch with the display named; docs(e2e): the hotkey-arming canary now also moves the pointer; docs(core): koko prefer help names the pill and digit hotkey readers; docs: digit hotkeys show a hidden workspace on its own display; wording fixes in ADR-0017, glossary and check 24; docs(preferred-display-switch): Issue 01 review resolution; docs(preferred-display-switch): Issue 01 re-review; test(e2e): name the koko switch in zones-01 c4 messages; docs(preferred-display-switch): Issue 01 re-review round 3. Deliver: There were two review rounds. Round 1 requested changes (work/01/review.md) and a fix round ran. Round 2 approved with one minor finding (work/01/review-2.md), which this step fixed. Fixed: - Round 2, finding 1 (minor): in e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts, two strings named the wrong action. The step now switches with the CLI command, but the c4 problem message (line 278) and check c4's `expect` text (line 304) still said "⌃⌥⌘4". Both now say "koko switch 4 --display MB". Check names did not change, so scenario-list.test.ts still matches. - The fix is in commit efe70ed2. The Resolution section is in review-2.md. There were no nits and no rejected findings. Checks run: - e2e `bun run typecheck`: exit 0. - `bun test src/scenarios-test/scenario-list.test.ts`: 23 pass, 0 fail. - `scripts/lint.sh`: exit 0. Not run: the live zones-01 scenario. It is owner-run. Tests: exit=0 at bf5b01e1 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/preferred-display-switch/01-deliver.log). Reviews: round 1: CHANGES_REQUESTED (.scratch/preferred-display-switch/work/01/review.md, by claude); round 2: APPROVED (.scratch/preferred-display-switch/work/01/review-2.md, by claude); round 3: APPROVED (.scratch/preferred-display-switch/work/01/review-3.md, by claude).

- 2026-12-02, manual check 24 steps 1-7 by Claude on the owner's Mac, koko 0.2.709-0354a05, profile `home`, the AW2724HF as the main display. Pills clicked and hotkeys pressed with agent-desktop (physical events); results read from `koko state`, the pointer position and the `events` log. All as expected:
  - Step 1, pill 5 on the AW2724HF's bar: nothing moved (AW2724HF 2, built-in 5), the built-in display got the focus, `movePointer` to the built-in display. A mouse move right after followed at once.
  - Step 2, pill 3 on the built-in display's bar: the AW2724HF showed 3, the built-in display kept 5, `movePointer` to the AW2724HF. This is the case the bug report was about.
  - Step 3, pill 4 on the AW2724HF's bar: the AW2724HF showed 4, `movePointer skipped: already on the display`.
  - Step 4, a click on Spotify's title bar on the built-in display, then ⌃⌥⌘2: the AW2724HF showed 2, `movePointer` to the AW2724HF.
  - Step 5, the focus on the AW2724HF and the pointer moved to the built-in display with no click, then ⌃⌥⌘2: nothing moved, `movePointer` to the AW2724HF.
  - Step 6, ⌃⌥⌘N from the built-in display (the typed name did not reach a prompt; the workspace stayed "Workspace 6", no preferred display), ⌃⌥⌘B, then pill 6 on the built-in display's bar: workspace 6 opened on the AW2724HF (the main display), `movePointer` to the AW2724HF. The first click on that 20-point-wide pill logged a mouse-down but no `url` line, so sketchybar ran no click_script; the second click worked.
  - Step 7, `pointerFollowsDisplay` false (koko quit, settings.json edited, relaunched), workspace 3 hidden, pill 3 on the built-in display's bar: the AW2724HF showed 3, no `movePointer` line, the pointer stayed on the built-in display. The setting was set back to true and koko relaunched.
  - Not checked: whether the pointer stalls on the next move (felt by hand only) and which window gets the next click; step 5's keyboard came from a click on the AW2724HF's bar, not ⌘Tab.

- 2026-12-02: the `E2E:` line read `full, displays-01; hand check 24 ...`, which the runner refuses (`unknown token`). The owner chose displays-01 and zones-01 as this Issue's live sign-off in place of `full`: displays-01 covers two displays, and zones-01 had a step changed here. The hand check moved to its own line.

- 2026-12-02, e2e run 20261202-050105-828d12e: ~/Library/Application Support/koko-spaces-e2e/runs/20261202-050105-828d12e/report.md, FAIL; none PASS. Both scenarios failed at their start, 0 checks run: the harness did not find the VS Code window it opened (see `.scratch/e2e-vscode-title/issues/01-the-harness-misses-the-vs-code-project-window.md`). Not a koko result.
- 2026-12-02, e2e run 20261202-051124-828d12e: ~/Library/Application Support/koko-spaces-e2e/runs/20261202-051124-828d12e/report.md, FAIL; none PASS. The same failure. The Issue stays ready-for-human until a run of displays-01 and zones-01 passes.

- 2026-12-02, e2e run 20261202-052041-828d12e: ~/Library/Application Support/koko-spaces-e2e/runs/20261202-052041-828d12e/report.md, FAIL; none PASS. Past VS Code (fixed in ad8931ba), the start stopped at `no Claude window in koko state`: Claude ran with no window, and the window it opened later was not tracked until koko relaunched (`.scratch/late-first-window/issues/01-a-running-apps-first-window-is-not-tracked.md`).
- 2026-12-02, e2e run 20261202-052313-828d12e: ~/Library/Application Support/koko-spaces-e2e/runs/20261202-052313-828d12e/report.md, FAIL; none PASS. displays01.c3 failed on this Issue's rule: ⌃⌥⌘4 showed Web on the MacBook, where it was parked, not on the focused AW. Step 3 now uses `koko switch 4 --display AW` (d2a2567b). The other fails were harness drift, fixed in 342ceaf5 and d2a2567b.
- 2026-12-02, e2e run 20261202-053024-828d12e: ~/Library/Application Support/koko-spaces-e2e/runs/20261202-053024-828d12e/report.md, FAIL; none PASS. zones-01 CHECK, 47/0/1: c9 not exercised, kh refused the outer-edge drag (Chrome's right edge is on the MacBook's border with the AW). displays-01 FAIL, 15/0/0: steps 1-3 PASS, c3 included; step 4 stopped with `focus moved to the MacBook, not the AW` before ⌃⌥⌘B.
- 2026-12-02, e2e run 20261202-053334-828d12e (`--only displays-01`): ~/Library/Application Support/koko-spaces-e2e/runs/20261202-053334-828d12e/report.md, FAIL; none PASS. The same stop at step 4.
- 2026-12-02, e2e run 20261202-053759-3441c7a, in arrangement B (the MacBook below at (242,1080), set with displayplacer and put back after): ~/Library/Application Support/koko-spaces-e2e/runs/20261202-053759-3441c7a/report.md, FAIL; none PASS. zones-01 CHECK, 45/0/3: kh refused the drags of steps 4-6 (the owner's WhatsApp and Spotify frames near the start). displays-01: the same stop at step 4.
- Step 4's stop is after `koko switch 4 --display AW`, a named-display switch, which this Issue and Issue 02 leave as it was; displays-01 never ran past its start before 2026-12-02. Every restore failed at `koko-defaults` (read-back) and was finished by hand, the desk checked against the re-home record each time.
- 2026-12-02: the owner closed this Issue on the live checks that cover its change: zones-01 CHECK 47/0/1 in run 20261202-053024-828d12e (only c9, an outer-edge drag kh cannot do in this arrangement), and displays-01 steps 1-3 PASS, c3 included. displays-01 from step 4 on goes to `.scratch/displays-01-step-4-focus/issues/01-the-keyboard-ends-on-the-macbook-after-web-shows-on-the-aw.md`.
- 2026-12-02, manual check 24's hand part by the owner, koko 0.2.709-0354a05: after steps 1, 2 and 4, the pointer followed the next mouse move with no stall, and the next click, with no further move, went to the window under the pointer, all three times.
