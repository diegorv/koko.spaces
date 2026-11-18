# 02: Save a zone layout as a template

**What to build:** "Save as template" adds the current zone layout to the template picker under a name, so it can be reused in other workspaces. Choosing it copies it, as with built-in templates (UX-8). User templates live in a separate settings file with its own `schemaVersion`, apart from the runtime state (SW-34, SW-35).

**Blocked by:** 01

**Status:** needs-triage

- [ ] Codec tests for the settings file: a round trip, its own `schemaVersion`, and an undecodable file kept aside as `.bad`.
- [ ] Build-mode panel model tests: user templates appear after the built-in ones, and choosing one copies it into the workspace.
- [ ] The typecheck check and the full suite pass.

## Comments
