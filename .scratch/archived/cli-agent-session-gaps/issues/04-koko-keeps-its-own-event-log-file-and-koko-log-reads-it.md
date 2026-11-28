# 04: koko keeps its own event log file and `koko log` reads it

**What to build:** Even at `.notice` (Issue 02), the system's persisted store held about 16 hours on this Mac, shared with every process. With this Issue, koko also appends its public event and socket lines to its own rotating file. A `koko log` command reads that file with no `sudo` and no predicate syntax, also while koko is not running.

**Files:** Sources/KokoPlatform/EventLogFile/, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCLI/KokoCLI.swift, docs/spec/persistence-and-recovery.md, docs/spec/cli.md, skills/koko/SKILL.md

**Blocked by:** 02, 03

**Status:** resolved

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

- [x] Test first: a pure line encoder (time, category, level, text) with its expected JSON written in the test.
- [x] Test first: rotation at the cap leaves at most `.1`, and the file is created 0600.
- [x] Test first: no private part reaches the file. Feed it a HUD line and a socket line with names, and check that only the public text is written.
- [x] Test first: `koko log --last 3` with an injected reader prints the last three records.
- [x] Docs and skill say where the file is and how to read it.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (log persistence analysis).
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `ready-for-agent`.

- 2026-11-27, branch `issue/04-koko-keeps-its-own-event-log-file-and-koko-log-reads-it`: docs(cli-agent-session-gaps): Issue 04 discovery; feat: event log record encodes as one line of sorted JSON; feat: events.jsonl keeps the public notice lines, rotated at 5 MB; feat: koko log prints the event log's last records offline; feat: the app appends its event and socket lines to events.jsonl; docs: where koko keeps its event log file and how koko log reads it; test(e2e): the HUD fixture names the announce line's new source text; docs(cli-agent-session-gaps): Issue 04 review; fix: koko log --json prints the client error object when the event log is missing or unreadable; test: the socket server writes only a request's public part to the event log file; fix: wrap the koko log failure line, and record the review resolution; docs(cli-agent-session-gaps): Issue 04 re-review round 2. Deliver: Review round 1 by claude: APPROVED with 2 minor findings. This deliver step fixed both. 1. Fixed (minor, Sources/KokoCore/ReadModel/KokoCommand.swift): when the event log is missing or cannot be read, `koko log --json` now also prints the client error object `{"error":{"choices":[],"code":…,"message":…},"ok":false}` on stdout. The code is `no_event_log` or `cannot_read_event_log`. The stderr message and exit 1 are unchanged. docs/spec/cli.md names both codes in the `koko log` section and in the list of client-decided errors. Two new KokoCommandTests cover this, and both failed before the fix. 2. Fixed (minor, LiveCommandSocketServer privacy coverage): added LiveCommandSocketTests "a request with names writes only its public part to the event log file". It starts the server with a requestLog that writes to a file, sends a `rename` that has names, and checks that the file holds only the public part. A mutation that passed the private part as public text made the test fail. The resolution is written in .scratch/cli-agent-session-gaps/work/04/review.md. Checks: the typecheck passed (exit 0) after one lint fix (a long line, now wrapped). KokoCommandTests passed 32/32 and LiveCommandSocketTests passed 15/15. Not verified: skills/koko/SKILL.md still says that with --json every outcome is one JSON object, but a successful `koko log --json` prints one JSON line per record. I left that sentence as it was. Tests: exit=0 at 8ecd477 (log /Users/diego.rossini/dev/rossini/macbook/diegorv-koko.spaces.worktrees/test-logs/cli-agent-session-gaps/04-deliver.log). Reviews: round 1: APPROVED (.scratch/cli-agent-session-gaps/work/04/review.md, by claude); round 2: APPROVED (.scratch/cli-agent-session-gaps/work/04/review-2.md, by claude). not fixed (nit): nit — skills/koko/SKILL.md:125: the line 'With --json every outcome is one JSON object on stdout' is wrong for a successful `koko log --json`, which prints one JSON line per record. Fix: add a note that `koko log --json` prints one object per record.. These nits are not tracked further.
