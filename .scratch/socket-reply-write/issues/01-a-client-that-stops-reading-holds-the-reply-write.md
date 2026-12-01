# 01: A client that stops reading holds the command socket's reply write

**Status:** needs-triage
**Blocked by:** none

## Problem

SW-45 keeps `@concurrent` for CPU work and short blocking calls, and sends a blocking wait that can last to its own `Thread`, bridged with a continuation. `LiveCommandSocketServer.send(_:to:)` (`Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift`) is `@concurrent`, cites SW-45, and writes the reply with blocking `write` calls in `SocketCalls.writeAll`. `admit` caps each call with `SO_SNDTIMEO` set to the idle timeout, 2 s by default.

A reply larger than the local socket buffer (`net.local.stream.sendspace` and `recvspace` are 8192 bytes on macOS), such as a large `state` read model, waits for the client to read it. When the client stops reading (suspended with Ctrl-Z, for example), the first `write` returns the partial count after 2 s and `writeAll` retries, so the second one fails with `EAGAIN` 2 s later. That is up to twice the idle timeout on a cooperative-pool thread. The server answers connections one at a time, so later commands wait that long too.

The `koko` command reads its reply at once, so this needs a stalled or misbehaving client of the same user.

## To decide

- Move the write to its own `Thread`, bridged with a continuation (SW-45). A write the answer loop still awaits frees the pool but keeps later commands waiting.
- Or keep it `@concurrent` and name a write capped by a send timeout as an exception in SW-45, so the server's `(SW-3, SW-45)` citation stays true.

## Comments

- 2026-12-01: Found in review of `fix/socket-tests-off-the-pool`, which changed SW-45 and left `Sources/` alone. The two 2 s waits were measured with an `AF_UNIX` socket pair, `SO_SNDTIMEO` of 2 s, a 64 KiB write in a `writeAll`-style loop and a peer that never reads. The stall inside koko itself is traced from the code, not run.
