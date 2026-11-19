# 23: Boot session from the boot session uuid

**What to build:** koko recognises its own windows again after a quit, a crash or a reinstall. Today the boot session id comes from `kern.boottime`, which macOS adjusts while the Mac runs (the release gate saw it move by 0.24 s within one boot). A relaunch then reads the persisted state as another boot session, drops every window record, and every window joins the active workspace: the other workspaces come back empty. The boot session id is taken from `kern.bootsessionuuid` instead, which changes only on a real boot.

**Files:** Sources/KokoPlatform/BootSession/, Tests/KokoPlatformTests/, GLOSSARY.md, .scratch/mvp-01-one-display/spec.md

**Blocked by:** none

**Status:** resolved

**Notes:**

- Found by the release gate on 2026-11-18 (items 10 and 11, and every reinstall): persisted `bootSession` 1789992793535834, the same boot's next launch 1789992793778795. This settles the open question of Issue 09 (`kern.boottime` versus `kern.bootsessionuuid`).
- **Keep `BootSessionID` an `Int64`**: the reader derives the value from the uuid (for example its first 8 bytes, read big-endian), so the codec, the runtime-state schema and every test that builds a `BootSessionID(rawValue:)` stay as they are. A runtime state written before this change holds a boot-time value that matches no uuid-derived one, so its first launch after the update is read as another boot session once (workspaces, names and zone layouts kept, windows rejoin the active workspace): accepted, no migration.
- The uuid parse lives in a small pure function (string in, `BootSessionID?` out) so it is tested without the kernel; `current()` reads the sysctl and calls it. When the sysctl fails or the string is not a uuid, keep today's fallback: id 0 and an error log line.
- Update the docs that name the kernel boot time: `GLOSSARY.md` ("boot session") and the spec's line "The boot session id comes from the kernel boot time".
- Real-system check for the main session after delivery (not a test): reinstall with windows in two workspaces and see both come back.

**User stories:** 78, 82.
**Glossary:** boot session, live binding, re-match.
**Rules:** SW-22, SW-23; ADR-0005.

- [x] A test of the parse function: a uuid string gives the same id every time; two different uuids give different ids; a malformed string gives nil.
- [x] A test that `BootSessionReader.current()` returns the same non-zero id on two calls.
- [x] The doc comments of `BootSessionReader` and `BootSessionID`, `GLOSSARY.md` and the spec say the id comes from the boot session uuid.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/23-boot-session-from-the-boot-session-uuid`: `BootSessionReader` now reads `kern.bootsessionuuid` and derives the `BootSessionID` from the uuid through a pure parse function; doc comments, `GLOSSARY.md` and the spec name the boot session uuid. Fix round after review 1: a test pins `current()` to the uuid source, tighter doc comments. Tests: typecheck and lint exit 0; `BootSessionReaderTests` 6 passed; full suite at 7e4bc9d exit 0 (135 tests in 27 suites and 281 tests in 34 suites, 0 failures). Reviews: round 1 APPROVED, round 2 APPROVED.
