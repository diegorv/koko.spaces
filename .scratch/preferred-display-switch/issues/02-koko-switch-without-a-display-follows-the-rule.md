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

**Status:** ready-for-agent

Multi-display status: placement differs from today only with two or more displays. Not hand-checked.

- [ ] Parser test, written first and seen failing: `koko switch 3` with no `--display` is no longer a usage error; `--dry-run`, `--if-rev` and `--json` work without it.
- [ ] Core test: a `koko switch` with no display for a hidden workspace that prefers the AW2724HF, while the built-in display has the focus, shows it on the AW2724HF and issues no pointer move.
- [ ] Core test: a `koko switch` with no display for the workspace another display shows moves no window, gives that display the keyboard and issues no pointer move.
- [ ] Core test: with `pointerFollowsDisplay` true, the CLI's switches above still issue no pointer move, while the same switch from a pill or ⌃⌥⌘N does (Issue 01).
- [ ] Resolver test: `--display` given keeps today's replies, the `refused` one for a workspace another display shows included.
- [ ] `docs/spec/cli.md`, `koko switch --help` and the koko skill describe the switch without `--display`.
- [ ] The typecheck (`swift build --build-tests && scripts/lint.sh`) and the full suite pass.

E2E: hand check 24 in `docs/manual-checks.md`, with the CLI steps below added.

## Manual checks

- Setup as Issue 01's check, the pointer on the built-in display. From a terminal, `koko switch 3`: the AW2724HF shows 3 and the pointer stays on the built-in display.
- `koko switch 5` while the built-in display shows 5 and the AW2724HF has the keyboard: nothing moves, the built-in display gets the keyboard, and the pointer stays where it was.

## Comments

- 2026-12-01: opened with Issue 01. The owner chose "the CLI follows the rule without moving the pointer" in a survey.
