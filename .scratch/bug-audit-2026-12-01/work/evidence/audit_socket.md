# Command socket audit at 8a893529

No new P0/P1 in the reviewed transport workflows. No user socket, live app or real settings were accessed. Evidence below is a source trace. No additional Swift test run was needed for this report.

## Scope and exclusions

Verified server start after single-instance admission and engine startup, the Darwin filesystem address limit, directory and socket permissions, peer identity checks, capped request framing, protocol mismatch, client timing, stale-socket handling, reply dispatch and termination. Compared the implementation and the existing temporary-socket test suite with ADR-0013 and the archived CLI reviews.

- A suspended reader can hold up replies. The open ticket `.scratch/socket-reply-write/issues/01-a-client-that-stops-reading-holds-the-reply-write.md` already records it. No duplicate ticket.
- The receive timeout measures idle time between reads. An earlier review explicitly accepted that behavior for the same-user transport (`.scratch/archived/cli-evolution/work/01/review.md`, disposition of finding 4). The standard CLI sends a complete line. No new severe defect.
- Historical missing no-SIGPIPE protection on the shutdown pipe and retry without backoff on descriptor exhaustion are fixed in `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift` at lines 89 and 216. The line-size regression test now exercises valid padded requests.

## Lower-priority observations

1. **P2 — an inaccessible command socket can produce a successful offline state read.** With the app running, if a filesystem permission problem prevents traversal of its socket directory while the support folder and state file remain readable, `connect` can fail with `EACCES`. The client treats every connection error as `.notRunning` (`LiveCommandSocketClient.swift:29–31`). `KokoCommand.swift:67–72` then returns the persisted desk with status 0 and incorrectly says the app is stopped. The result explicitly labels its source as a file, which limits impact. Restrict the fallback to genuine absent/refused cases, surface other connection errors, and pin the choice with a test that uses an isolated, inaccessible socket directory and readable fake state.
2. **P2 — invalid revision values appear in the public event log.** An automation mixing up a workspace name and `--if-rev` passes arbitrary text through the parser (`CommandParser.swift:982–989`). The log formatter inserts it directly in `publicPart` (`CommandLogLine.swift:41–48`). A failed mutation is recorded (`CommandLogLine.swift:74–76` and `EventLog.swift:27–34`). Correctly formed values are ordinary PID/counter strings, so impact requires a malformed argument. Redact malformed revision values before publication or validate their syntax in both paths that receive them. A pure formatter regression using an invented non-sensitive sentinel can pin this without a live socket.
