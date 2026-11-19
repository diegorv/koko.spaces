# Issue 23 discovery

Small platform change; no earlier work folder to repeat. Issue 09 (work/09) introduced `BootSessionReader` and left the boot-session source as an open question; this Issue settles it.

## Files
- `Sources/KokoPlatform/BootSession/BootSessionReader.swift:5-19`: `current()` reads `kern.bootsessionuuid` (a string) instead of `kern.boottime`; a new pure `id(fromUUIDString:) -> BootSessionID?` does the parse. Doc comment says the id comes from the boot session uuid.
- `Sources/KokoCore/Workspace/BootSessionID.swift:1-2`: doc comment only (stays an `Int64`, codec unchanged).
- `Tests/KokoPlatformTests/BootSessionReaderTests.swift` (new): parse tests and the `current()` test.
- `GLOSSARY.md:188` ("Boot session") and `.scratch/mvp-01-one-display/spec.md:339`: "identified by the boot session uuid".

## Plan (test first)
1. Parse tests (fail: no function) -> `id(fromUUIDString:)` with Foundation's `UUID(uuidString:)`, first 8 bytes of `uuid` read big-endian into a `UInt64`, then `Int64(bitPattern:)`.
2. `current()` test (two calls, same non-zero id) -> read the sysctl into a byte buffer, decode up to the NUL as UTF-8, call the parse. On sysctl failure or a nil parse: id 0 and an error log line (same as today).
3. Docs: the two doc comments, glossary, spec.

## Prior art
Swift Testing with raw-identifier names and `@Test(arguments:)` for the malformed cases (SW-20), as in `CoordinateFlipTests` / `ProbeTextTests`. `current()` is tested against the real kernel, the way `LiveRuntimeStateFileTests` uses a real folder.

## Risks
- Two uuids that differ only in their last 8 bytes give the same id. Accepted by the Issue (it suggests the first 8 bytes); a v4 uuid's first 8 bytes carry 60 random bits.
- A runtime state written before the change is read as another boot session once (Issue notes: accepted, no migration).
- A uuid whose first 8 bytes are all zero would give id 0, the fallback value; not handled (not a real boot uuid).

## Defaults taken
- Parse accepts what `UUID(uuidString:)` accepts (either case, with hyphens); anything else is nil.
- The parse test asserts the exact value for one uuid (first 8 bytes big-endian), which also pins "the same id every time" across launches.
- Read buffer of 64 bytes (the uuid string is 36 characters plus NUL); a too-small buffer makes the sysctl fail and takes the fallback.
