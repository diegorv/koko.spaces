# Modes end when asked, and replies say what changed

**Status:** ready-for-agent (owner decisions 2026-11-25)

Origin: the 2026-11-24 audit of the CLI and hotkeys (`work/audit-findings.md`, from `.scratch/workspace-move-swap/work/`), after the owner's principle: a command does what it says, never an implicit side effect. Owner's order: third of the four audit features.

## The problem

- Show all has no explicit off: a switch, a move, `koko new`, `koko delete` and others end it as a by-product and re-park every window.
- Any switch, `koko new`, show all or delete on any display ends build mode on the build display and closes its name prompt and the template/variant prompts.
- Replies say `focusOnly: true` or `changed: false` when the command re-asserted the whole desk or ended a mode; SKILL.md says "nothing changed".
- During show all, `send` (hotkey and bare `koko send`) acts on the shown workspace's last-focused window, not the window just clicked.
- In build mode, ⌘Tab or a Dock click on a parked window moves it into the workspace being built; outside build mode the same gesture switches workspace.
- Esc is swallowed globally while building, and Esc in the variant prompts ends build mode.
- Ending show all by switching to the active workspace or by ⌃⌥⌘M leaves the keyboard on a window it just parked.

## Questions for the owner (Claude's recommendation in brackets)

1. Show all: explicit off (⌃⌥⌘0 toggles, `koko show-all --off`), and other commands stop ending it? [Toggle plus `--off`. Commands that would move windows during show all are refused with a hint, as `zone` is today.]
2. Build mode: only ⌃⌥⌘M, Esc, Done or the build display's own switch ends it; actions on another display leave it alone? [Yes.]
3. ⌘Tab/Dock in build mode moving a window into the workspace being built: keep (it is how build mode gathers windows) or make it an explicit panel action? [Keep, but the panel says so and the HUD names the window moved.]
4. Replies: `focusOnly` only when nothing else happened, `changed` true when a mode ended, and a list of what ended (`ended: ["showAll", "buildMode", "namePrompt"]`)? [Yes.]
5. During show all, `send` without `--window`: refuse, or use the clicked window? [Use the window that has the keyboard; refuse when that is not a tracked window.]

## Owner decisions, 2026-11-25

All answered with Claude's recommendation:

1. Show all gets an explicit off: ⌃⌥⌘0 toggles it, and `koko show-all --off`. Commands that would move windows during show all are refused with a hint, as `zone` is today. (The survey said ⌃⌥⌘A by mistake; show all is ⌃⌥⌘0, `HotkeySettings.swift:55`.)
2. Build mode ends only by ⌃⌥⌘M, Esc, Done or a switch on the build display itself; actions on another display leave it alone.
3. ⌘Tab/Dock pulling a parked window into the workspace being built is kept; the panel says so and the HUD names the window.
4. Replies: `changed: true` when a mode ended, an `ended` list (`["showAll", "buildMode", "namePrompt"]`), and `focusOnly` only when nothing else happened.
5. The send hotkey during show all uses the window that has the keyboard; refused with a HUD when that window is not tracked. (The CLI already requires `--window`.)

Owner, same day: only CLI commands are refused during show all; hotkeys still end it, with a HUD.

Not decided, left out: Esc swallowed globally while building, and Esc in the variant prompts ending build mode instead of the prompt (audit, medium).

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Show all has an explicit off (⌃⌥⌘0 toggles, `koko show-all --off`; the CLI refuses moves during show all) | none |
| 02 | Build mode ends only when asked | 01 |
| 03 | A window brought in while building is announced | 02 |
| 04 | Replies say which modes ended (`ended`) | 03 |
| 05 | Send during show all sends the window with the keyboard | 04 |

Run after explicit-cli 07–08: 01 and 04 change the same resolver and reply code.
