# CLI agent session gaps

On 2026-11-27 an agent (Claude Code, through the bundled koko skill) arranged the owner's two-display desk with the `koko` CLI for about an hour: templates, sends, zones and seats, `new`, `move-workspace`, `prefer` and a `renumber` rotation. The session surfaced gaps in what the CLI can do, in what `koko state` tells a client, and in what koko leaves in its log. Afterwards the owner asked for every gap to be fixed and for the log to persist as much useful detail as possible.

Ten read-only analyses, one per gap, read the code and docs. Their findings are folded into the Issues below. The file:line references come from those reads; recheck them before editing.

## What happened in the session

- The agent read `displays[].activeWorkspace` as the workspace number. It is the id (`docs/spec/koko-state.md:21`). After the rotation the two differed, and the agent misreported three times which workspace the Dell showed.
- The owner asked for accordion zones twice. The CLI has no accordion command: only the build-mode panel marks a zone.
- The owner said "workspaces 2 and 3 live on the Dell". `koko prefer` was the nearest tool, but a preferred display never steers a switch (ADR-0011). `prefer` is also missing from `koko state` and from the revision.
- `koko move-workspace 2 --display <Dell>` created an empty "Workspace 3 (new)" on the MacBook. Nothing ever deletes it.
- After `koko send` into a hidden workspace, the windows still read `display: <Dell>`, and the agent could not tell parked from on screen. A third Chrome window that macOS listed (centre inside the Dell) was missing from `koko state`, with no reason given.
- `koko new --if-rev` got `revision_conflict` while the owner was switching back and forth: a desk that changes and changes back still fails the check.
- The log held only about 5 minutes (242 lines, all `events` at `.info`, about 80 % `pointer`, `observed` and `activated`), and it had no line for any CLI request.
- Multi-step arrangements need template, then a send per window, then a show, then `zone --seat` per window, with each revision chained by hand. A number rotation needed three pairwise renumbers.

## Tickets

In [`issues/`](issues/).

| # | Issue | Blocked by | Status |
|---|---|---|---|
| 01 | The koko skill and help pages cover what the session tripped on | none | ready-for-agent |
| 02 | Useful event lines persist and noise stays in debug | none | ready-for-agent |
| 03 | Every CLI request leaves one log line with its outcome | 02 | ready-for-agent |
| 04 | koko keeps its own event log file and `koko log` reads it | 02, 03 | ready-for-agent |
| 05 | `koko state` gives workspace and zone numbers, whether a window is parked, and each workspace's preferred display | none | ready-for-agent |
| 06 | `koko state` shows each workspace's preferred display | none | wontfix (merged into 05) |
| 07 | `koko state` shows pending moves and the windows koko does not track | 05 | ready-for-agent |
| 08 | An if-revision that saw the same desk is accepted | none | ready-for-agent |
| 09 | `koko accordion` marks a zone accordion | none | ready-for-agent |
| 10 | A workspace move fills the other display without minting a workspace | none | ready-for-agent |
| 11 | A switch opens a hidden workspace on its preferred display | 05 | ready-for-agent |
| 12 | `koko renumber --order` sets every number in one command | none | wontfix |
| 13 | `koko send --zone` places the window on arrival | none | wontfix |
| 14 | A preferred display survives a change of monitor | none | needs-triage |

Order proposed: 01 first (text only, fixes most agent mistakes at once), then 02 → 03 (the log), 05 and 08 (read model and revision), then the Issues that wait for owner decisions.

## Owner decisions, 2026-11-27

Answered in a survey after the analysis:

- **11:** a hotkey or URL switch with no display opens a hidden workspace on its preferred display, and the keyboard follows. Menu, ⌃⌥⌘B, ⌘Tab and `koko switch` without `--display` are not steered. ADR-0011 and the glossary are amended first.
- **09:** `koko accordion` works outside build mode, on a shown or hidden workspace. No padding command yet.
- **10:** a move fills the display it left with that display's `previous`, and makes a workspace only when none qualifies. Nothing is deleted automatically.
- **13 and 12:** not built (`wontfix`). The seat recipe and three `renumber` swaps cover them, and Issue 01 writes both in the skill.
- **04:** koko keeps its own log file (5 MB, two files) and `koko log` reads it.
- **06, merged into 05:** `preferredDisplay` is in `koko state` and the revision; offline it comes from `settings.json`. It lands in Issue 05's schema 7 bump.
- **14:** a preference names a role, not a display key. Still `needs-triage`: the rule that crossed the two workspaces at the display change is read first.

## Out of scope

- `koko send --zone` and `koko renumber --order` (Issues 13 and 12, `wontfix`).
- A batch or "apply plan" request. `docs/spec/cli.md:830` already rules it out and `docs/decisions/future-candidates/classify-c.md:148-155` classes it as too complex. The analysis agreed: sequential commands plus Issue 08 and Issue 01's arrangement recipe cover the need.
- `log config` and `OSLogPreferences`: the first needs `sudo`, and both would persist the noise into the same short-lived store.
- Compatibility: the "no compatibility" rule of `.scratch/daily-workflow-gaps/spec.md` holds. A schema bump sets the old file aside.
