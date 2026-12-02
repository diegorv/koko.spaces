# 02: `koko switch` without `--display` shows the workspace on its own display, and never moves the pointer

**What to build:** `koko switch <workspace>` with no `--display` places the workspace by Issue 01's rule, its own display, and leaves the mouse pointer where it is. Today it is a usage error (exit 2, "koko: switch needs --display"). `koko switch <workspace> --display <display>` keeps today's behaviour.

The owner's rule (2026-12-01): a pill, a shortcut or the CLI takes you to a workspace where it is; a hidden one appears on its own display. Agents run `koko` in the background, so the CLI never moves the pointer: an agent's switch must not take the mouse from the owner mid-task.

`--display` became required so that the CLI never picks the focused display silently (explicit-cli Issue 01, `docs/spec/cli.md`, "koko switch"). Issue 01's rule never reads the focused display, so a switch with no `--display` stays explicit about where it lands.

## Decisions (owner, 2026-12-01, by survey)

1. **Placement.** As Issue 01 decisions 2 to 4: a workspace a display already shows stays there, and that display gets the keyboard; a hidden one is shown on its preferred display, else the display its most recently used window is parked on, else the main display. This holds for a workspace given by number or by name; one with no number has no preferred display.
2. **The pointer.** A `koko switch` never moves the pointer, whatever `pointerFollowsDisplay` says.
3. **A named display** (`--display`, `--display focused` included) keeps today's behaviour, its `refused` reply for a workspace another display shows included.

**Files:** Sources/KokoCore/Command/, Sources/KokoCore/Events/, Sources/KokoCore/ReadModel/, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/cli.md, docs/spec/switching-and-show-all.md, docs/manual-checks.md, skills/koko/SKILL.md

**Blocked by:** 01

**Status:** resolved

Multi-display status: placement differs from today only with two or more displays. Not hand-checked.

- [x] Parser test, written first and seen failing: `koko switch 3` with no `--display` is no longer a usage error; `--dry-run`, `--if-rev` and `--json` work without it.
- [x] Core test: a `koko switch` with no display for a hidden workspace that prefers the AW2724HF, while the built-in display has the focus, shows it on the AW2724HF and issues no pointer move.
- [x] Core test: a `koko switch` with no display for the workspace another display shows moves no window, gives that display the keyboard and issues no pointer move.
- [x] Core test: with `pointerFollowsDisplay` true, the CLI's switches above still issue no pointer move, while the same switch from a pill or ⌃⌥⌘N does (Issue 01).
- [x] Resolver test: `--display` given keeps today's replies, the `refused` one for a workspace another display shows included.
- [x] `docs/spec/cli.md`, `koko switch --help` and the koko skill describe the switch without `--display`.
- [x] The typecheck (`swift build --build-tests && scripts/lint.sh`) and the full suite pass.

Hand check: 24 in `docs/manual-checks.md`, with the CLI steps below added. No live e2e scenario covers `koko switch` without `--display`.

## Manual checks

- Setup as Issue 01's check, the pointer on the built-in display. From a terminal, `koko switch 3`: the AW2724HF shows 3 and the pointer stays on the built-in display.
- `koko switch 5` while the built-in display shows 5 and the AW2724HF has the keyboard: nothing moves, the built-in display gets the keyboard, and the pointer stays where it was.

## Comments

- 2026-12-01: opened with Issue 01. The owner chose "the CLI follows the rule without moving the pointer" in a survey.

- 2026-12-01, branch `issue/02-koko-switch-without-a-display-follows-the-rule`: docs(preferred-display-switch): Issue 02 discovery; feat(cli): koko switch parses without --display; feat(core): a switchToOwnDisplay event places as a pill does and moves no pointer; feat(cli): koko switch without --display resolves to the workspace's own display; docs(cli): koko switch and koko prefer help describe the switch without --display; test(engine): koko switch with no display gives the other display the keyboard and moves no pointer; test(engine): the event log names a switchToOwnDisplay with shown before and after; docs: specs, koko skill, glossary, ADR-0017 and manual check 24 describe koko switch without --display; style: swift format the switchToOwnDisplay changes; docs(preferred-display-switch): Issue 02 discovery matches the build; docs(preferred-display-switch): Issue 02 review; docs(cli): koko switch without --display ends modes on the focused display; the keyboard moves only from another display; docs(preferred-display-switch): Issue 02 re-review round 2. Deliver: Review round 1 (claude): APPROVED, with 2 minor findings and 1 nit. A fix round then fixed all three (commit e902217c). 1. minor, fixed: the help said the focused display is never read, and so did cli.md. In fact, when another display shows the workspace, the switch acts on the focused display and ends build mode and the name prompt there. Fixed in the docs only, because this matches the pill rule the Issue adopts. The `koko switch` help, docs/spec/cli.md (the switch section, the --display paragraph and the `focused` selector), skills/koko/SKILL.md and the CommandParser doc comment now say this and tell the reader to check the reply's `ended`. They also say the focused display never decides where a hidden workspace goes. KokoCommandHelpTests checks the new sentences and that the old one is gone; I ran it and saw it fail before changing the help. The code was not changed. The owner could still decide that the CLI should leave modes alone, as it leaves the pointer alone. 2. minor, fixed: the HarnessBug message in e2e/src/drivers/koko.ts now says "the suite always names a display" instead of "koko refuses it". 3. nit, fixed, because it changes the help text the CLI prints: the help, cli.md and the skill now say the keyboard goes to the display that shows the workspace only when another display shows it. Checks: KokoCommandHelpTests 13/13 and CommandParserTests 48/48 passed. The Swift typecheck and lint passed. e2e koko.test.ts passed 19/0 and the e2e typecheck passed. Tests: exit=0 at f2de0ca3 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/preferred-display-switch/02-deliver.log). Reviews: round 1: APPROVED (.scratch/preferred-display-switch/work/02/review.md, by claude); round 2: APPROVED (.scratch/preferred-display-switch/work/02/review-2.md, by claude).

- 2026-12-02, manual check 24 steps 8-9 by Claude on the owner's Mac, koko 0.2.709-0354a05, `pointerFollowsDisplay` true. Both as expected:
  - Step 8, the AW2724HF showing 2, the built-in display 5, the focus and the pointer on the built-in display: `koko switch 3` showed 3 on the AW2724HF (`switchToOwnDisplay 3`, reply `display` the AW2724HF, `changed: true`), and the pointer stayed on the built-in display, no `movePointer` line.
  - Step 9, the built-in display showing 5, the focus on the AW2724HF (a click on its bar): `koko switch 5` moved nothing (`changed: false`), the focus went to the built-in display, and the pointer stayed on the AW2724HF.
