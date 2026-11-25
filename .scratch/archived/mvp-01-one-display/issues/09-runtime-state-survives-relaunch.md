# 09: The runtime state survives a relaunch

**What to build:** koko keeps its whole workspace state in the runtime state and reads it at launch, so quitting koko and starting it again keeps the workspaces, their numbers, zone layouts and window memberships (re-matched by live binding), and the menu shows the same window counts as before. After the Mac restarts, workspaces, names, numbers and zone layouts are kept, and the open windows join the workspace the user was on. A damaged file never blocks a launch, and a second copy of koko hands over to the running one and exits before it touches the file.

**Blocked by:** 07, 08

**Status:** resolved

**Notes:**

- **Codec** (SW-32, SW-35):
  - `Codable` for the state types, as JSON, pretty-printed with sorted keys;
  - dictionaries keyed by koko's id types encode as JSON objects with string keys (`CodingKeyRepresentable`, Issue 02), and enum cases encode with their labels;
  - a top-level `schemaVersion`, decoded first, with a migration entry point made of pure step functions. Version 1 decodes as is, and an unknown newer version is treated as undecodable;
  - new fields default through `decodeIfPresent`, and unknown fields are ignored;
  - the drag state is never encoded.
- **Runtime-state file** (SW-15, SW-33, SW-34): a `RuntimeStateFile` protocol with a live implementation (an atomic write in Application Support, in the folder named after the bundle id) and an in-memory fake. Encoding is CPU work, so it is `@concurrent` (SW-45). An undecodable file is renamed with `.bad`, and koko starts as on first launch (story 83).
- **Engine**: after each event that changed the persisted part of the state, it writes the runtime state before doing anything else. Issue 10 proves that the write comes before the first effect. Title-only changes are written debounced, after a few seconds, and flushed immediately on quit and on screen lock.
- **`launched` with a persisted state** (core), as in the spec's "Core rules" table:
  - Same boot session: re-match by live binding (pid, process start within 0.5 s, window id). Matched windows keep their membership and placements. Unmatched records are dropped. Unmatched managed main-display windows join the active workspace.
  - Another boot session: workspaces, numbers and zone layouts are kept; every window record and member is dropped; every managed main-display window joins the active workspace; nothing is parked.

  Resuming the desk (effects for windows out of place) and rescuing stray windows in every `launched` case come in Issue 12.
- **Quit**: the menu's Quit sends `quit`, which sets the clean-shutdown flag. The Engine writes the runtime state, then the app terminates. Unparking on quit and logout comes in Issue 12.
- **Single instance** (story 89, SW-46): the very first step at launch, before the runtime state or any UI is touched. If another koko with the same bundle id is running, the new copy posts a notification asking it to show itself (its setup window when untrusted), then exits. The running instance wins.

**User stories:** 16 (counts after a relaunch), 77 (write), 78 (re-match), 82, 83, 89.
**Glossary:** runtime state, re-match, live binding, boot session, fingerprint, crash recovery.
**Rules:** SW-15, SW-16, SW-22, SW-27, SW-32, SW-33, SW-34, SW-35, SW-43, SW-45, SW-46; ADR-0005.

- [x] Codec tests: a state with two workspaces, members, both placement kinds, two display configurations and a parked window round-trips through JSON to an equal value; the JSON has a top-level `schemaVersion` and sorted keys; every dictionary in it is a JSON object with string keys, and no `_0` key appears; an unknown extra field is ignored; a missing optional field decodes to its default; the drag state is absent from the JSON.
- [x] A test through the fake runtime-state file: undecodable content, or an unknown newer `schemaVersion`, leaves the bytes kept aside under a `.bad` name and gives a first-launch state.
- [x] Reducer tests for `launched` with a persisted state of the same boot: a window whose pid, window id and process start (within 0.5 s) match keeps its membership and placement; one whose process start differs is dropped; an unknown managed window joins the active workspace.
- [x] A reducer test for another boot session: workspaces, numbers, names and zone layouts are kept, every old window record is dropped, every current managed window joins the active workspace, and no effect is returned.
- [x] Engine tests with the in-memory file and an injected clock: a membership change is written once per event; a title-only change is written once after the debounce, and at once on quit and on screen lock; quit writes the clean-shutdown flag as true.
- [x] The single-instance check runs before the runtime state is read: a launch test with a fake instance detector shows that with another instance present nothing is read and the launch ends.
- [x] The random-sequence generator includes save-and-relaunch cycles, same boot and other boot, and the invariants hold after each relaunch.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-17, from Issue 04's review: `eligibility` is part of `WorkspaceState`'s `==`. The Engine's "persisted part changed" check must compare only the persisted part, not whole states, or eligibility-only changes will trigger writes.
- 2026-11-18, branch `issue/09-runtime-state-survives-relaunch`: the runtime state (`state.json`, schema-versioned codec with migrations) is saved by the Engine (per event, title changes debounced, at once on quit and screen lock) and restored on launch (same boot keeps matching windows; another boot keeps workspaces and drops window records). The single-instance check runs before the read. Review fixes: one bundle id shared by the single-instance check and the state file, an order-dependent migration test plus a version-2 start, error logging with the description private; the `kern.boottime` drift risk is left as a question for the user. Typecheck exit 0; full suite (`swift test`) at 6195d69 exit 0, 0 failures. Reviews: round 1 APPROVED, round 2 APPROVED.
