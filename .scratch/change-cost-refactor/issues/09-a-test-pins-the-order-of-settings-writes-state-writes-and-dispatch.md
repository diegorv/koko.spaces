# 09: A test pins the order of settings writes, state writes and dispatch in the Engine's step

**Status:** needs-triage
**Blocked by:** none

**What to build:** A new Engine test file records, in one ordered list, each settings save, each runtime-state write and each dispatched effect of a step, and compares that list with a literal one for five situations. The order that ADR-0005 and the settings code rely on becomes a checked fact before Issues 10 and 11 move that code. Tests only.

**Order:** waits for `bug-audit-2026-12-01` Issues 10 and 14. Issue 10 changes, on purpose, the order of the settings and state writes at a renumber, and 14 changes when a variants write counts as done. This test pins what they leave. The status moves to `ready-for-agent` when both are resolved.

Source: [spec](../spec.md), M4. Discovery: [work/09/discovery.md](../work/09/discovery.md), with the order read from the code for each situation and the test doubles the file needs.
Decisions:
- A new file with its own recorder and its own doubles for the state file and the HUD, because the shared fakes cannot append to one list. No existing test or support file is edited, so it does not collide with the Issues that edit the dispatch tests.
- What is pinned is only what the code makes a rule. At eb97bf0a: a renumber's settings save has *returned* before the state write begins (the state write waits for it); the core has re-handled the rule settings before the state write (seen by reading the Engine's state from inside the state file double, since those fields are not in the file); variant and profile settings are saved after the state write; a quit dispatches its restores, waits for them, writes the state and saves no settings.
- Not pinned: the order between a variants or profile save and the same step's dispatch. The save starts in a task, so that order is scheduling and not a rule.
- The lists are written from the first run and then read against the code, entry by entry. The discovery expects entries the spec did not name (a reorder also saves the variant definitions, which are keyed by number; a display change may too). They are listed, not filtered out.

## Problem and evidence

Today's tests pin that every window call comes after the state write that records it, and that a quit restores before its clean-shutdown write. None looks at settings saves. The Engine's step makes up to three of them at two different moments, and the discovery could not confirm the order by running anything.

## Acceptance criteria

- [ ] **Five situations, each a literal list:** a reorder that moves a workspace an app rule names by number; a variant rename; an observation that makes the core choose another display profile; a launch whose saved profile is the one the displays choose (no profile save); a quit.
- [ ] **The renumber's save is complete first:** with the settings save held open, the state write does not begin; released, it does.
- [ ] **The re-handle comes first:** the state file double reads the Engine's rules during the write and sees them renumbered.
- [ ] **It guards:** each rule above is seen failing on one deliberate reordering in the step, then the change is reverted. No file under `Sources/` changes.
- [ ] **What could not be pinned is written down** under `## Comments`, with the reason.

## Comments

- 2026-12-03: Filed from the spec as `needs-triage` only because it waits for Issues outside this folder, which relay's `Blocked by` cannot name. No `E2E:` line: tests only.
