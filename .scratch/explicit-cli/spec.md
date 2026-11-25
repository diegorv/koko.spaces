# The CLI names its targets

**Status:** ready (defaults taken by Claude while the owner slept, 2026-11-24; confirmed by the owner, 2026-11-25)

Origin: the 2026-11-24 audit of the CLI and hotkeys (`work/audit-findings.md`, from `.scratch/workspace-move-swap/work/`), after the owner's principle: a command does what it says, never an implicit side effect. Owner's order: second of the four audit features, after explicit-seats.

Claude's framing, to confirm: a hotkey has no arguments, so acting on the focused display and window is its nature. The CLI has arguments, so it names every target and its reply says what it acted on.

## The problem

- Without `--display`, a command acts on the focused display: the one koko last saw focused (last activated window, last click, last switch, or just opening the status menu). It can change between a read and a command, and `--if-rev` does not guard it (focusedDisplay is not in the revision).
- `send` and `zone` without `--window` act on the "front window" of that display, which the reply never names; from a terminal koko tracks it is the terminal itself.
- `template`, `save`, `variant*`, `seat`, `unseat`, `delete` cannot name a workspace: they act on whatever the display shows.
- `koko switch 3 --display X` silently becomes "focus display Y" when Y shows 3 (`focusOnly: true`). ⌃⌥⌘B does the same when `previous` is on the other display.
- `koko://switch` with a display that is gone switches the focused display instead.
- A digit-only workspace or variant name is shadowed by the number selector, and destructive commands take the number.
- `send` either hides a window or moves it to another display depending on where the target is shown; `send` moves the keyboard differently per form.
- `koko new` always takes the keyboard and moves the focused display.

Already handled by workspace-move-swap Issue 01: the move's reply naming what the source display shows, and the move leaving the source display's `previous` alone.

## Questions for the owner (Claude's recommendation in brackets)

1. `--display` required on every display-scoped CLI command (`switch`, `new`, `delete`, `template`, `variant*`, `save`, `seat`, `unseat`), with `--display focused` as the explicit way to say "the focused one"? [Yes.]
2. `--window` required on `send` and `zone`, with `--window front` as the explicit way to say "the front window"? [Yes.]
3. Workspace-scoped commands take a workspace (`--workspace <ws>`) instead of "whatever the display shows"? [Yes, for `template`, `save`, `variant*`, `seat`, `unseat`; refused when that workspace is not shown where a window must move.]
4. `koko switch` to a workspace another display shows: refuse with a hint (`move-workspace`/`swap`, or `koko focus-display`), or keep the focus-only reply? [Refuse, and add `koko focus-display <display>`. The hotkey keeps the focus-only behavior.]
5. `koko://switch` with a display that is gone: do nothing, or the focused display? [Do nothing (and log).]
6. Digit-only names: forbid them in `rename`/`new --name`/variant names, or require `name:<x>`? [Forbid.]
7. Every reply names what it acted on: display, workspace, window, variant? [Yes.]
8. `send` to a workspace shown on another display moves the window there: keep, or require `--follow`? [Keep, and say it in the reply and HUD.]

Breaking for scripts and the koko skill; no compatibility (owner, 2026-11-22).

## Defaults taken, 2026-11-24 (owner asleep; to confirm)

The owner asked for "all the CLI Issues, in sequence" before going to sleep, with these questions unanswered. Claude took its own recommendations, except where noted, so the work could run overnight. Each is reversible; the owner reviews them in the morning.

1. Yes: `--display` required on `switch`, `new`, `delete`, `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `save`, `seat`, `unseat` (as on `move-workspace` and `swap`); `--display focused` names the focused display explicitly.
2. Yes: `--window` required on `send` and `zone`; `--window front` names the front window explicitly.
3. **Deferred**, not taken: a `--workspace` selector for workspace-scoped commands changes what `template`, `variant*`, `save`, `seat` and `unseat` can reach (hidden workspaces) and overlaps explicit-seats. With 1 and 7, the display is named and the reply names the workspace, so the target is explicit; `--workspace` waits for the owner.
4. Yes: `koko switch` to a workspace another display shows is refused with a hint; new `koko focus-display <display>`. The hotkey keeps the focus-only move.
5. Yes: `koko://switch` (and every switch event) naming a display that is not connected does nothing.
6. Yes: a workspace or variant name of digits only is refused by `rename`, `new --name`, `variant-add` and `variant-rename`.
7. Yes: every mutation reply names what it acted on (workspace, window, variant).
8. Yes: `send` to a workspace shown on another display keeps moving the window there; the reply's messages say so.

## Owner decisions, 2026-11-25

- Defaults 1, 2 and 4–8: confirmed as merged.
- Default 3: yes. `template`, `variant*`, `save`, `seat` and `unseat` take `--workspace <ws>`, reaching hidden workspaces too; refused when a window would have to move and that workspace is not shown. `--variant` stays optional on `seat`/`unseat` (the active one by default; `acted` names it), per explicit-seats question 6. New Issue to write.
- Default 8, HUD: yes. When a `send` (hotkey included) moves a window to a workspace on another display, the HUD says so too, as the reply's message does. New Issue to write.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | `--display` is required on every display-scoped command | none |
| 02 | `--window` is required on `send` and `zone` | 01 |
| 03 | `koko switch` refuses a workspace shown elsewhere; `koko focus-display` | 02 |
| 04 | A switch naming a display that is not connected does nothing | 03 |
| 05 | Names of digits only are refused | 04 |
| 06 | Every reply names what it acted on | 05 |
| 07 | Workspace-scoped commands take `--workspace` instead of `--display` | 06 |
| 08 | A send to another display says so in the HUD | 07 |

They run in this order, one at a time: each changes `CommandParser`, the help, `docs/spec/cli.md` and `skills/koko/SKILL.md`. They start after workspace-move-swap Issue 01 is merged (it adds `koko swap` and rewrites `move-workspace`).
