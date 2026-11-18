# 02: The menu bar shows Workspace 1

**What to build:** koko launches and the menu bar shows its glyph next to "Workspace 1". The menu lists the workspaces by number, with a checkmark on the active one and its ⌃⌥⌘ digit beside it, then Quit. Behind this sits the real core (the workspace state, the single `handle(_:)` entry point, the first-launch rule and the invariants checker) and a minimal Engine; no windows are read yet, so Workspace 1 starts empty.

**Blocked by:** 01

**Status:** resolved

**Notes:**

- **Core model** (ADR-0002, ADR-0007), in `KokoCore`, following the type shapes in the spec's "The core model" section:
  - every state type from day one: workspace state, desk and desk view, workspace, member, arrangement, placement, tracked window, visibility, and the closed-app policy field (stored, unused);
  - a member has an optional window key and an optional fingerprint snapshot (the one encoding of a missing app, MVP 02); a tracked window's live binding is never optional;
  - the id types used as dictionary keys (`WindowKey`, `MemberID`, `ZoneID`, `DisplayID`, `DisplayConfigurationID`) conform to `CodingKeyRepresentable`, and enum cases with associated values have labels, so Issue 09's codec writes plain JSON objects;
  - a display id is the display's UUID plus its index among connected displays with the same UUID, ordered by position; a display configuration id is a canonical string of the sorted display ids;
  - a zone layout type that wraps the ported zones with a stable zone id each. Choosing a template copies it into the workspace, never by reference (UX-8);
  - ids and window keys minted from counters in the state (SW-43);
  - equality and `Sendable` everywhere. Encoding comes with the codec in Issue 09.
- **Events and effects**: declare only the cases this Issue handles (`launched`). Each later Issue adds its own cases, so the exhaustive switches (SW-40) list every place a new case must be handled.
- **Observation** (core value): the displays only for now, each with its display id, frame, visible frame and whether it is the main display, in the core's top-left global space (SW-41). Window data is added in Issue 04.
- **First launch**: `launched` with no persisted state creates Workspace 1 (number 1, name "Workspace 1"). It is active, the view is normal, and its arrangement for the current display configuration holds a copy of the Halves template on the main display. The clean-shutdown flag is false while running.
- **Invariants**: one checker for the eight invariants in the spec's "Core rules" section, used by every core test after every step (SW-23). Implement the window-related ones fully now, even though no window exists yet.
- **Random sequence**: a seeded test feeds 1,000 events built from the cases that exist and checks the invariants after each step. The test owns its generator, a small seeded generator in the test support folder (SW-47), so the core stays deterministic. Each later Issue adds its new events to this generator.
- **Status menu model**: a pure projection of the state. The label is the active workspace's name; a name longer than 12 characters shows its first 11 characters and an ellipsis (story 15). Rows are ordered by number, then by creation, with unnumbered workspaces last. The active row has a checkmark, numbered rows show "⌃⌥⌘n", and Quit comes last. Rows are display-only until switching lands in Issue 11.
- **Displays**: a display provider protocol (SW-15) with a live implementation and a fake. The live one copies Plonk's display identity by UUID, without the legacy index fallbacks (SW-44, notices updated), and takes a `Sendable` snapshot on the main actor.
- **Boot session**: read from the kernel boot time, at the platform boundary.
- **Engine** (SW-13), in `KokoPlatform`:
  - it owns the state and runs one serial loop on the main actor, consuming one `AsyncStream` of events (SW-7, SW-12);
  - it applies `handle` and publishes the state through `@Observable` (SW-18);
  - at launch it sends `launched` with no persisted state, an observation of the displays and the boot session.

  The app renders the menu from the status menu model. Dependencies are wired in one composition root (SW-16).

**User stories:** 14, 15, 16 (without window counts), 20 (without windows), 21, 91, 97.
**Glossary:** workspace, workspace number, active workspace, desk, arrangement, zone, zone layout, template, display, main display, display configuration, event, effect, observation, invariant, status menu model, Engine.
**Rules:** SW-2, SW-7, SW-12, SW-13, SW-15, SW-16, SW-18, SW-20, SW-23, SW-30, SW-36, SW-40, SW-41, SW-43, SW-44, SW-47; ADR-0002, ADR-0007.

- [x] A reducer test shows that `launched` with no persisted state and an observation of one display creates exactly one workspace, numbered 1, named "Workspace 1" and active in the normal view. Its arrangement for the current display configuration holds a copy of the Halves template on the main display.
- [x] A test shows that changing the zone layout copied into a workspace leaves the built-in template unchanged.
- [x] Display id tests: two displays that report the same UUID get different display ids, ordered by position; the display configuration id of a set of displays is the same whatever order they are listed in.
- [x] Each of the eight invariants has a test that builds a state violating it and sees the checker report it.
- [x] A seeded random-sequence test feeds 1,000 events and checks the invariants after every step, and the same seed always produces the same final state.
- [x] Status menu model tests: the label shows the active name; a 30-character name shows as its first 11 characters followed by an ellipsis; rows are ordered by number with a checkmark on the active one and the "⌃⌥⌘n" text; an unnumbered workspace comes last with no shortcut text.
- [x] An Engine test with the fake display provider shows that events sent in order are handled in that order, and that the published state equals the reducer's result.
- [x] `KokoCore` has no `Date()`, `UUID()`, randomness or environment read, and the lint's import fence passes.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-17, branch `issue/02-menu-bar-shows-workspace-1`: workspace state with first launch creating "Workspace 1" on a copy of Halves, display ids told apart by position, the invariant checker with a seeded 1,000-event random sequence, the status menu model, and the Engine with the live display provider feeding the `MenuBarExtra` label and rows. Fix round after review 1: the menu draws the model's shortcut key, the generator puts the main display at the origin, the Engine's lifetime is documented, `Item` got a doc comment. Full suite (`swift test`) at 26ba68e: exit 0, 69 tests passed, 0 failed. Reviews: round 1 APPROVED (4 minor/nit findings, fixed), round 2 APPROVED (no findings).
