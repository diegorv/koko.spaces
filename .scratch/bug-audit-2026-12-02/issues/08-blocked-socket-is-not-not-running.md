# 08: A socket the CLI cannot reach is not reported as "koko is not running"

**What to build:** The CLI reports "koko is not running" only when there is no socket or nothing listens on it. Any other connect failure (a sandbox that blocks the socket, a permission error) is its own error, with its own exit code, and never falls back to the state file.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (CLI area; a second reading confirmed the code path)

## Problem and evidence

`Sources/KokoPlatform/CommandSocket/LiveCommandSocketClient.swift:29-31` treats every `connect` failure the same ("any failure to connect means there is no koko to answer", `guard ... connect(fd, $0, $1) == 0 else { return .notRunning }`). On `.notRunning`, `koko state` prints `state.json`'s desk (`source` "file") with exit 0 and "koko is not running, so this is the desk from ..." (`Sources/KokoCore/ReadModel/KokoCommand.swift:61-72`).

Trigger: an agent runs `koko state` inside a Claude Code sandbox whose `allowUnixSockets` does not list koko's socket, while koko runs. `connect` fails with a permission error, and the agent reads a stale desk with exit 0 and tells the owner koko is down. `koko ping` says the same. `skills/koko/SKILL.md:165` already warns that a sandbox can make `koko ping` look like koko is not running, and `docs/spec/cli.md` lists it as an open point. The 2026-12-01 audit noted it (`.scratch/bug-audit-2026-12-01/work/evidence/audit_socket.md`, P2) but filed no Issue.

That a sandbox returns `EPERM` here is runtime knowledge this audit did not check.

## Acceptance criteria

- [ ] Only `ENOENT` and `ECONNREFUSED` mean not running.
- [ ] Any other connect errno exits with a transport error code (pick one in `cli.md`'s table) and a message naming the socket path and the error, with no `state.json` fallback.
- [ ] A test with a socket folder of mode 0000 pins the new path; the existing not-running tests still pass.
- [ ] `cli.md` and `SKILL.md` describe the new error and drop the caveat.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. Not reproduced.
