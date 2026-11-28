# 11: A switch opens a hidden workspace on its preferred display

**What to build:** On 2026-11-27 the owner said "workspaces 2 and 3 live on the Dell" and later "workspace 5 is on the Dell". They meant that those workspaces belong to the Dell and alternate there. The agent set `koko prefer` for each. But a preferred display never steers a switch: ⌃⌥⌘3 with the MacBook focused still shows workspace 3 on the MacBook.

The preference has three readers: a `--switch` app rule, a move's fill and a replug's fill (`WorkspaceState+AppRules.swift:43-66`, `+DisplayAssignment.swift:40`, `:66-75`). A switch acts on `display ?? targetDisplay` (`WorkspaceState+Handle.swift:88-91`, `+Switch.swift:40-55`).

This is by design:

- ADR-0011 says "Switches, ⌘Tab, comebacks and display changes … never read it".
- ADR-0010 keeps one global pool with no home display.
- GLOSSARY.md lists "home display, force assignment" under _Avoid_.

Building the owner's wish therefore amends ADR-0011 and the glossary first.

With this Issue (if the owner agrees), a switch that names no display opens a hidden workspace on its connected preferred display. A display that is named always wins.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift, Sources/KokoCore/Command/CommandResolver.swift, Tests/KokoCoreTests/PreferredDisplaySwitchTests.swift, Tests/KokoPlatformTests/EngineEveryDisplayTests.swift, docs/adr/0011-a-workspace-may-prefer-a-display.md, GLOSSARY.md, docs/spec/displays.md, docs/spec/switching-and-show-all.md, skills/koko/SKILL.md

**Blocked by:** 05

**Status:** wontfix

**Notes:**

- Blocked by: 05 (so a client can read the preference in `koko state`).
- It reads the preference as stored today, a display key. `.scratch/display-profiles/` later moves preferences to slots of a profile; that feature adapts the read then.
- Proposed rule: when `display == nil` and the workspace is hidden, act on its preferred display if that display is connected, else on `targetDisplay`. This mirrors `followAppRules`. A shown workspace keeps the focus-only move, and the preference never moves a shown workspace.
- Edge cases:
  - The preferred display is disconnected (lid closed, unplugged): the focused display switches, as the rules path already does.
  - The preferred display shows a workspace the owner is using: it is hidden and becomes `previous` there, so ⌃⌥⌘B on that display brings it back. Focus jumps display: visible and recoverable.
  - Build mode on the focused display stays, because `endModes` only looks at the display that switches.
  - An unnumbered workspace has no preference.
  - ⌃⌥⌘B and ⌘Tab comebacks call `switchDesk` directly and are not steered unless the owner says so.
- Workspace creation could also set a preference (⌃⌥⌘N or build mode on display D prefers D, or `koko new --prefer`). Decide that here (question 5) and build it in this Issue or a follow-up.

**Owner decisions, 2026-11-27:**

- A switch that names no display, from a hotkey or a `koko://` URL, opens a hidden workspace on its connected preferred display. A named display (the CLI, `display=`) always wins.
- The keyboard follows to the preferred display. A workspace shown on the other display keeps the focus-only move.
- Not steered: menu rows, ⌃⌥⌘B, ⌘Tab comebacks and `koko switch` without `--display` (the owner chose "only hotkey and URL"). Assumed, not asked: a new workspace does not inherit a preference.
- ADR-0011 and the glossary are amended first, in this Issue.

**Owner decision, 2026-11-27 (triage of Issue 14), amending the list above:**

- A window of a hidden workspace that gets the focus (`activated`, a ⌘Tab comeback included) opens its workspace on the workspace's connected preferred display, not on the display the window is parked on. This replaces "⌘Tab comebacks are not steered". Seen that day: an `activated` at 19:20:32 UTC showed workspace 3 on the MacBook though the owner wanted it on the external display.
- This Issue no longer waits for Issue 14 (`wontfix`, replaced by `.scratch/display-profiles/`).

**Questions that were asked:**

1. Should a hotkey or URL switch with no display open a hidden workspace on its preferred display, even when that hides what is on that display?
2. Should the same hold for menu rows, ⌃⌥⌘B, ⌘Tab comebacks, and `koko switch` without `--display` (today that resolves to "focused")?
3. A preferred workspace shown on the other display: keep the focus-only move, or move it home (an implicit move, against "a command does what it says")?
4. Should the keyboard follow to the preferred display, or stay where it was?
5. Should a new workspace prefer the display it was created on?

- [ ] ADR-0011 amended (or a new ADR) and the glossary updated, before any code.
- [ ] Test first, with fixture A plus `appRulesChanged(rules: [], preferredDisplays: [3: external])`:
  - With the MacBook focused and workspace 3 hidden, ⌃⌥⌘3 gives `shown[external] == ws3`; the MacBook keeps its workspace; `previous[external]` is the workspace the external display hid; `focusedDisplay` is the preferred display; only the external display's old windows are parked.
  - With the lid closed, a preference for a display that is not connected is ignored, and the focused display switches.
  - `.switchToNumber(3, display: macBook)` shows workspace 3 on the MacBook whatever it prefers.
  - A workspace shown on the MacBook keeps the focus-only move, and no window moves.
  - ⌃⌥⌘B, menu rows and `koko switch` without `--display` are not steered.
- [ ] Test first, in `EngineEveryDisplayTests`: `koko://switch?n=3` with no display is steered.
- [ ] Existing tests that set a preference and then switch with no display: any that fail are named in the Comments with the owner's answer that changes them.
- [ ] Specs and skill updated (replace Issue 01's "never a plain switch").
- [ ] The typecheck check and the full suite pass.

E2E: presets-03, displays-01

## Comments

- 2026-11-27: opened from the CLI session review (preferred display and ownership analyses). The owner's own words in the session: "nao quero mostrar os dois ao mesmo tempo, quero que ambos fiquem no dell".
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `ready-for-agent`.
- 2026-11-27: Issue 06 was merged into Issue 05, so `preferredDisplay` in `koko state` now comes from Issue 05. Blocked by changed from 06 to 05.
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so its feature could be archived.
