# 11. A workspace may prefer a display

Status: accepted, 2026-11-22. Amends [ADR-0010](0010-a-workspace-per-display.md). Amended by [ADR-0014](0014-move-hides-swap-is-explicit.md), by crossings-and-rules owner decision 4 (2026-11-25, below) and by ADR-0010's [2026-11-25 replug amendment](0010-a-workspace-per-display.md#amendment-2026-11-25-a-replug-takes-back-only-a-hidden-or-held-workspace) (a display coming back whose returning workspace stays elsewhere is filled as a move fills its source, reading the preference), and by [display-profiles Issue 04](#amendment-2026-11-28-the-preference-names-a-slot-of-the-active-profile) (the preference names a slot of the active profile, and a monitor that arrives reads it). Amended by [ADR-0015](0015-waiting-places-live-beside-members.md) (an empty workspace has no members and no waiting or provisional place), and by [ADR-0016](0016-a-waiting-place-beats-an-app-rule.md) (a waiting place beats an app rule). Amended by [ADR-0017](0017-a-number-switch-shows-a-hidden-workspace-on-its-own-display.md) (a pill or ⌃⌥⌘N shows a hidden workspace on its preferred display).

## Context

ADR-0010 says a workspace has no home display: it is shown wherever a switch puts it, and AeroSpace's workspace-to-monitor force assignment is not built. The owner's AeroSpace setup routes each app's new windows to its workspace (`on-window-detected`), and the owner wants Spotify's workspace on the AW2724HF whichever display has the keyboard. App rules (`.scratch/daily-workflow-gaps/issues/03-an-apps-new-window-opens-in-its-workspace.md`, owner answers 4 and 5) need to know which display shows a hidden workspace when a ruled window opens for it.

## Decision

- Each numbered workspace may name a preferred display, kept in `settings.json` (`preferredDisplays`, from the workspace number to the display's `DisplayID.key`) and set in the Settings window.
- It is read in one case only: a ruled app's new window opens for a workspace no display shows. The preferred display switches to it when it is connected; otherwise the focused display does. A workspace another display already shows stays there, and the window moves to it.
- A preferred display that is not connected is ignored, and when it comes back nothing moves because of the preference: it gets its returning workspace, as ADR-0010 says.
- Switches, ⌘Tab, comebacks and display changes keep ADR-0010's rules and never read it, except a replug that fills a display whose returning workspace the owner put on another display (ADR-0010, amended 2026-11-25), which fills it as a workspace move fills the display it left.

## Consequences

- "A workspace has no home display" still holds for everything but a ruled window's switch; the glossary names the exception **Preferred display**.
- A ruled window can switch a display other than the one it opened on and other than the focused one. That is visible and recoverable with ⌃⌥⌘B on that display.
- Moving a workspace that is already shown to another display stays a separate command (daily-workflow-gaps Issue 02); the preferred display never moves a shown workspace.
- Since crossings-and-rules owner decision 4 (2026-11-25; a command does what it says, never an implicit side effect), a ruled app's new window switches no display and takes no keyboard unless its rule has `switch` (`koko rule-set --switch`, the Settings window's Workspaces page's "Switch to it"): shown on another display it moves there, hidden it is parked with its workspace. So among rules only a `switch` rule reads the preferred display; a rule without `switch` ignores it, and the switch described above happens only for a `switch` rule.
- The preference is kept by workspace number but follows the workspace: a reorder or `koko renumber` moves it with the workspace (workspace-move-swap Issues 03-04), and deleting the workspace removes it with its app rules and its variants entry (crossings-and-rules Issue 03, owner decision 3, 2026-11-25), so a workspace created later with that number inherits none of them.

## Amendment, 2026-11-28: the preference names a slot of the active profile

`.scratch/display-profiles/spec.md`, Issue 04. A workspace's preferred display is a slot of the active profile (`koko prefer <ws> <slot>`), kept in that profile's `preferredDisplays` in `settings.json`, by workspace number; each profile keeps its own. The preferred display is the connected display with that slot. The Settings window shows it and no longer edits it. A file from before keeps a display key per number at its top level; reading it moves each key to the slot of a profile rule that lists that display's UUID and drops the others.

It gains one reader: a monitor that arrives with no returning workspace shows the lowest-numbered hidden workspace that prefers its slot, else the lowest-numbered hidden empty one, else a new one, and the preference is read only when the active profile has no saved arrangement for the new combination (the saved arrangement decides). A workspace another display shows is never picked. The readers above keep their rules; whether a switch with no display steers to the preferred slot's display is cli-agent-session-gaps Issue 11's decision.

## Note, 2026-12-01: pills and ⌃⌥⌘N read it

[ADR-0017](0017-a-number-switch-shows-a-hidden-workspace-on-its-own-display.md) gives the preference another reader, and settles the question the 2026-11-28 amendment left to cli-agent-session-gaps Issue 11: a pill or ⌃⌥⌘N, which name no display, shows a hidden workspace on its preferred display when it is connected (else where its most recently used window is parked, else the main display). "Switches never read it" above now means every other switch.
