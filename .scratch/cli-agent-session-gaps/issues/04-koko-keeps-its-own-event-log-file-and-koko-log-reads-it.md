# 04: koko keeps its own event log file and `koko log` reads it

**What to build:** Even at `.notice` (Issue 02), the system's persisted store held about 16 hours on this Mac, shared with every process. With this Issue, koko also appends its public event and socket lines to its own rotating file. A `koko log` command reads that file with no `sudo` and no predicate syntax, also while koko is not running.

**Files:** Sources/KokoPlatform/EventLogFile/, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCLI/KokoCLI.swift, docs/spec/persistence-and-recovery.md, docs/spec/cli.md, skills/koko/SKILL.md

**Blocked by:** 02, 03

**Status:** ready-for-agent

**Notes:**

- Proposed: `~/Library/Application Support/dev.diegorv.koko-spaces/events.jsonl`, created with mode 0600 and appended on a background queue. At 5 MB it rotates to `events.jsonl.1`, so at most two files exist.
- Each record is `{time (ISO 8601), category, level, text}`, where `text` is only the public string `EventLogLine` or `CommandLogLine` already builds. Never the HUD text, the dropped URL or any private part.
- Only lines at `.notice` and above are written, so the noise stays out.
- `koko log [--last <n>] [--category events|socket] [--json]` reads the file offline, like `koko state` falls back to `state.json`.

**Owner decisions, 2026-11-27:**

- koko keeps its own log file and `koko log` reads it: `events.jsonl` under Application Support, mode 0600, rotated at 5 MB with one rotated file (two files in all).
- Public parts only; only `.notice` and above are written. Assumed, not asked: `koko log` prints and does not follow.

**Questions that were asked:**

1. Are about 16 hours of `.notice` lines enough? If so, close this Issue as `wontfix` once Issue 02 ships.
2. What size cap, and how many rotated files?
3. Should `koko log` also follow (`--follow`), or only print?

- [ ] Test first: a pure line encoder (time, category, level, text) with its expected JSON written in the test.
- [ ] Test first: rotation at the cap leaves at most `.1`, and the file is created 0600.
- [ ] Test first: no private part reaches the file. Feed it a HUD line and a socket line with names, and check that only the public text is written.
- [ ] Test first: `koko log --last 3` with an injected reader prints the last three records.
- [ ] Docs and skill say where the file is and how to read it.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (log persistence analysis).
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `ready-for-agent`.
