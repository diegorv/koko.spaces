# 03: An app's new window opens in its own workspace

**What to build:** A new window joins the workspace shown on the display it opens on (MVP 03 Issue 04). The owner's AeroSpace setup routes each app to its workspace as its windows open (`on-window-detected`: Chrome → 1, kitty, VS Code and GitHub Desktop → 2, Slack → 3, KokoBrain and Claude → 4, Spotify → 5). Without it, every app the owner opens lands wherever they happen to be and has to be sent by hand (the 2026-11-22 run sent eight apps one by one).

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Sources/KokoSpaces/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** none

**Status:** needs-triage

**Notes:**

- Likely shape: rules in `settings.json`, bundle id → workspace number (and maybe a zone, see Issue 04), editable in the Settings window. A new window of a ruled app joins that workspace instead of the one shown where it opened; if that workspace is hidden, the window parks there.
- Open questions for the owner:
  1. Only new windows, or also the windows already open at koko's launch (a first launch or a relaunch)?
  2. When the target workspace is hidden: does the display switch to it (follow the app), or does the window park and the focus stay?
  3. A second window of the same app (a second Chrome window for workspace 6 in AeroSpace): one rule per app, or rules by window title too (aeroespace-space's `title` regex)?
  4. Does a rule also pick the display (AeroSpace's `workspace-to-monitor-force-assignment`), or only the workspace?
- Multiple displays: a ruled window opening on one display may join a workspace shown on the other; it then moves there.

- [ ] The owner answers the open questions (recorded in Comments), then the Issue is set to ready-for-agent with test-first criteria.

## Comments

- 2026-11-22, owner's answers (survey):
  1. Rules apply to new windows only; koko's launch and relaunch move nothing.
  2. When the app's workspace is hidden, the focused display switches to it and shows the new window, with the keyboard on it.
  3. Rules are by app (bundle id) only; window titles may come later.
  4. A workspace may have a preferred display: when a ruled app's window opens, its workspace shows on that display (like AeroSpace's workspace-to-monitor-force-assignment). What happens when that display is gone (fallback to the focused display) is for the criteria.

- 2026-11-22, owner's answers to the remaining questions (survey):
  5. When a workspace's preferred display is not connected, the workspace shows on the focused display; when the preferred display comes back, nothing moves by itself.
  6. Rules and preferred displays are edited in Settings (an "Apps" section, app → workspace; a preferred display per workspace) and saved in settings.json, which can also be edited by hand.
  Every question is answered: next step, test-first criteria and ready-for-agent.
