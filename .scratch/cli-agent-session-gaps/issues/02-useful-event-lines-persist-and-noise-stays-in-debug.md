# 02: Useful event lines persist and noise stays in debug

**What to build:** Every `events` line is `.info` today. macOS keeps `.info` in memory only, so `log show` after the 2026-11-27 session found about 5 minutes: 242 lines, of which 81 `pointer`, 61 `observed` and 51 `activated`. With this Issue, each line gets a level from one pure rule. Lines worth keeping go out at `.notice`, which persists to disk. Noise goes out at `.debug`, which `log stream --level debug` still shows live. Rare lifecycle lines in other categories move from `.info` to `.notice` too.

**Files:** Sources/KokoPlatform/Engine/EventLogLine.swift, Sources/KokoPlatform/Engine/Engine.swift (`:413`), Sources/KokoSpaces/AppDelegate.swift (`:43`), Sources/KokoPlatform/Hotkeys/HotkeyService.swift (`:137`), Sources/KokoPlatform/HUD/LiveHUD.swift (`:50`), Sources/KokoPlatform/Engine/EffectDispatcher.swift (`:128`, `:133`), Sources/KokoSpaces/KokoSpacesApp.swift (`:82`, `:97`, `:108`), Sources/KokoPlatform/Engine/Engine+Trust.swift (`:20`, `:28`), Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift (`:99`, `:120`), Sources/KokoPlatform/Launch/SingleInstance.swift (`:15`), Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift (`:19`), Tests/KokoPlatformTests/EventLogLineTests.swift, docs/spec/persistence-and-recovery.md (the "Event log" passage, `:232-246`)

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Facts checked by the analysis, from Apple's docs ([Generating Log Messages from Your Code](https://developer.apple.com/documentation/os/generating-log-messages-from-your-code)) and `man 5 os_log`:
  - Debug is not persisted. Info goes to a memory buffer. Default/Notice, Error and Fault persist "up to a storage limit".
  - On this Mac, `/var/db/diagnostics/Persist` held about 16 hours (503 MB, shared by the whole system). Longer retention is Issue 04.
- The level depends on the line, not only on the event kind. Add `EventLogLine.level(for event: Event, shownChanged: Bool, displaysChanged: Bool) -> OSLogType`:
  - `.notice`:
    - every switch, even one that changes nothing
    - send, zone (`putFrontWindowInZone`, `putWindowInZone`, `cycleZone`), focus, focus of a display
    - new, create and cancel of a workspace; rename, renumber, reorder, move, swap and delete of a workspace; show all, gather
    - template, variant, build mode, accordion, seat and unseat, `appRulesChanged`, quit
    - the `url`, `hotkey`, `announce` and `dropped park` lines
    - any event whose `shown` changed, and `observed … displays changed`
  - `.debug`: `observed` with the same displays and `shown` unchanged; `activated` and `pointer` with `shown` unchanged; `parkLanded`; `launched`.
- Keep the rule "`shown` changed gives `.notice`". The event that puts a switch back is exactly the line Issue 23 of daily-workflow-gaps added the log for (`.scratch/daily-workflow-gaps/issues/23-*.md`).
- Privacy stays as it is: the same public and private parts, and the HUD text private.
- Each call site becomes `logger.log(level: EventLogLine.level(…), "\(line, privacy: .public)")`, one line each.
- Lifecycle lines to `.notice`: app launched, quit, another copy running; Accessibility granted and revoked; socket listening and stopped; single instance; TCC entry reset. The analysis found these at `.info` in the files above.
- Update the "Event log" passage: which lines persist, and how to read them after the fact (`/usr/bin/log show --last 2h --predicate 'subsystem == "dev.diegorv.koko-spaces"'`) and live with everything (`log stream --level debug …`).
- Volume after the change: about 5 durable lines a minute against about 48, roughly 30 KB an hour (the analysis's estimate).

- [ ] Test first: `EventLogLineTests` covers `level(for:…)`, failing first because the function does not exist:
  - `switchToNumber` with `shown` unchanged gives `.notice`
  - `observed`, same displays, `shown` unchanged, gives `.debug`
  - `observed` with the displays changed gives `.notice`
  - `activated` that changes `shown` gives `.notice`
  - `pointer` with `shown` unchanged gives `.debug`
  - `renumberWorkspace` and `appRulesChanged` give `.notice`
- [ ] Every `events` call site and the lifecycle lines above use the new levels, and a review reads each call site.
- [ ] No existing log text changes: every existing `EventLogLineTests` expectation passes unedited.
- [ ] The "Event log" passage says what persists and how to read it.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (log persistence analysis).
