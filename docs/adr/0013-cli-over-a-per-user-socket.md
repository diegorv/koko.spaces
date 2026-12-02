# 13. The CLI talks to the app over a per-user socket

Status: accepted

## Context

On 2026-11-23 the owner asked for a `koko` command that drives the running app, for scripts, Raycast and Claude Code agents ([CLI evolution spec](../../.scratch/archived/cli-evolution/spec.md)). That request reopens the cut of "a CLI that changes anything" in [MVP 02 scope](../decisions/mvp-02-scope.md) and replaces the [earlier CLI control spec](../../.scratch/archived/cli-control/spec.md). Before that request the `koko` binary only read `state.json`, and the only way in from outside was the fire-and-forget `koko://switch` URL ([ADR-0009](0009-bar-bridge-before-the-cli.md)). Scripts need to know whether koko is running, what changed, or why a command was refused.

The `koko` binary ships inside the app bundle and the installer links that copy at `~/.local/bin/koko`, so a normal installation pairs the CLI with its app build.

## Decision

The running app listens on a Unix domain socket at `~/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock`.

- **Per user.** The socket lives in a `socket/` folder of its own, set to mode 0700 on every start, even when the folder already exists, because the umask decides the mode of a new folder. The socket file is set to 0600 after `bind`; the 0700 folder covers the moment between the two calls. The server also closes any connection whose peer uid (`getpeereid`) is not its own. Only the owner's own processes can reach it, so the CLI does not widen what other users on the Mac can do.
- **One JSON line each way.** For each valid request line of at most 64 KiB, the server writes one reply line and closes the connection. It logs a failed reply write and closes the connection even if the command already ran. A client that sends nothing within 2 s is dropped, and the client gives up when no complete reply comes within 5 s of the connect. Every message carries `protocol` (1 today). The socket is not a file, so it uses `protocol` instead of `schemaVersion` (SW-35): nothing is stored, nothing is migrated, and a request in another protocol gets a `protocol_mismatch` reply.
- **Not trust-gated.** The listener is not a `Service`. Services start on the Accessibility grant and stop on revocation, and `koko ping` must answer while koko is untrusted and before its first launch. Each command checks trust itself when it needs it.
- **After the single-instance check.** The listener starts in `KokoSpacesApp.init` right after `engine.start()`, which runs only in the copy that passed the single-instance check (SW-46). A second copy hands over and exits before it gets there, so it never touches the socket.
- **Stale socket and teardown.** At start, the server probes an existing socket file with `connect`. A refused connection means a file left by a crash, which is removed and replaced. An accepted connection means another server owns the path, which is left alone: the app logs it and does not listen. A path longer than 103 bytes (the 104-byte `sun_path` less its NUL) is refused the same way. When termination begins, the socket is closed and its file removed, before the windows come back.
- **Raw POSIX calls, no port of other code.** `socket`, `bind`, `listen`, `accept` and `getpeereid` in KokoPlatform, with the blocking work on one dedicated thread. The wire types, the parser and the uid check are pure, in KokoCore.

Rejected:

- **`/tmp`**: shared by every user and cleaned by the system; Application Support is already koko's folder.
- **TCP on localhost**: any local process of any user can connect, and there is no peer uid to check.
- **Network.framework**: it hides the file descriptor that `getpeereid` needs.
- **A port of AeroSpace's socket code**: it lives in `/tmp`, has no frame cap and no peer check. Nothing is copied, so [ADR-0008](0008-copy-mit-code-with-attribution.md) does not apply.

## Consequences

- The CLI is the supported interface; the socket's wire format is private to the app and the `koko` binary. `koko --help`, usage errors and `koko --version` never connect, so they work with koko closed.
- A successful mutation reply reports what the Engine accepted in memory. If a required `state.json` write fails, the Engine logs the failure and can still dispatch window effects and reply with success. See [the CLI verification behavior](../spec/cli.md#the-verify-gap).
- Exit 69 means koko is not running, not responding, or speaks another protocol, or the socket path is too long.
- The owner's 2026-11-23 request reopens the MVP 02 cut and the archived cli-control spec, and this ADR contradicts no accepted ADR. ADR-0009's bar bridge landed first and is unchanged: `snapshot.json`, the `deskChanged` notification and `koko://switch` stay as they are.
- Any process running as the owner can drive koko through the socket. That is the same reach the `koko` binary has, and more than the URL, which does no more than a hotkey.
