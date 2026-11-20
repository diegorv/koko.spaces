# 01: Configurable hotkeys

**What to build:** a settings window lets the user change every koko hotkey, warning when a combination is taken. The bindings table, already data since MVP 01, moves into the settings file with defaults equal to the MVP 01 keys. Decide at triage whether the recorder UI is ported from Plonk or taken from the KeyboardShortcuts package. Zero dependencies is the default.

**Blocked by:** none
**Also needs (other feature):** mvp-01-one-display #13 (bindings table); mvp-04-edit-and-share #02 creates the settings file (if MVP 04 has not landed, this Issue creates it)

**Status:** needs-triage

- [ ] Codec tests: a settings file without bindings decodes to the MVP 01 defaults, and a changed binding round-trips.
- [ ] Tests: a combination already used by another koko binding is reported as a conflict and not saved.
- [ ] An Engine test with a fake hotkey service: changing a binding unregisters the old key and registers the new one.
- [ ] The typecheck check and the full suite pass.

## Comments
