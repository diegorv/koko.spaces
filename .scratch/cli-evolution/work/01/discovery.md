# Issue 01 discovery: koko ping over a per-user socket

## Files that change
- `Sources/KokoCore/ReadModel/KokoCommand.swift:35-50`: the exact-array switch becomes `CommandParser`; `run` gains `version:` and `ask:`; help gains `koko ping` and `koko --version`.
- `Sources/KokoCore/SettingsWindow/AppVersion.swift:24-26`: add `wireText` ("0.4.0 (57)", nil when both values are nil); `text` unchanged.
- New `Sources/KokoCore/Command/`: `CommandProtocol` (version 1, the one-line encoder), `CommandRequest` (+ server-side line decode: request, protocol mismatch, invalid), `CommandReply` (custom Codable, success ping or failure), `CommandErrorCode` (only `protocol_mismatch` today, exit status by a switch with no default), `CommandParser`, `CommandPeer`, `CommandTransportResult` (+ `exitStatus`).
- New `Sources/KokoPlatform/CommandSocket/`: `CommandSocketPath`, `LiveCommandSocketServer`, `LiveCommandSocketClient`.
- `Sources/KokoCLI/KokoCLI.swift:12-29`: builds the client, passes `ask` and its `AppVersion`.
- `Sources/KokoSpaces/KokoSpacesApp.swift:74`, `:81`: one `AppVersion` for Settings and the server; the server starts after `engine.start()`, stored, handed to `AppDelegate`.
- `Sources/KokoSpaces/AppDelegate.swift:13-20`: `static var commandSocket`, stopped before `engine.terminate`.
- `scripts/install.sh:79`, docs (ADR-0013 is free), `GLOSSARY.md`.

## Plan
1. Core wire types + tests (`CommandReplyTests`, `CommandPeerTests`), then parser and `KokoCommand` cases (`KokoCommandTests`).
2. `CommandSocketPath` + tests, then server and client + `LiveCommandSocketTests`.
3. Wire the app and the CLI; docs; install.sh.

## Prior art
- `KokoCommandTests` closures and `didRead` flag; `LiveRuntimeStateFileTests` temp folder; `LiveDeskChangeNotifierTests` deadline loop.
- `LiveRuntimeStateFile(bundleID:)` for the Application Support folder.

## Defaults taken
- The server takes `app: String` as well as the handler, because it builds the `protocol_mismatch` reply itself: `LiveCommandSocketServer(path:app:handler:idleTimeout:)`. `app` is `wireText ?? "unknown"`; the client warns only when its own `wireText` is non-nil.
- `start()` returns whether it listens and logs why not. The listener thread owns the listening fd and the wake pipe's read end; `stop()` unlinks the file, wakes the thread (which closes the listener), finishes the stream and cancels the task. This avoids closing an fd another thread may be polling.
- A 64 KiB line means up to 65536 bytes before the newline (65537 read at most).
- A reply whose own `protocol` is not 1 decodes as a `protocol_mismatch` failure with a client-made message; any other undecodable reply line is `notResponding`. Any `connect` failure is `notRunning`.
- Usage errors keep today's "koko: unknown arguments: …" line plus help, for `ping` with extra arguments too.
- `CommandErrorCode` gets its own file (spec names the type), and `CommandProtocol` too; both are small additions to the Files list.

## Risks
- Live socket tests block: the client runs in a `@concurrent` helper so the main-actor consumer can reply.
- A server closing with unread bytes resets the connection: the client maps write errors and `ECONNRESET` to `notResponding`.
- `Bundle.main.infoDictionary` through the `~/.local/bin/koko` symlink: checked by hand after the build.
