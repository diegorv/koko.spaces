# 08: settings.json replaces the defaults keys

**What to build:** User settings get their own file, `settings.json`, next to `state.json` (SW-34). On the first launch without it, koko copies the `focusBorderColor`, `focusBorderWidth` and `barTopInset` defaults keys into it once and reads only the file from then on. The focus border and the bar inset behave exactly as today, now read from the file.

**Blocked by:** none

**Status:** resolved

**Notes:**

- SW-35 applies: a top-level `schemaVersion`, decode the version first, step-by-step migrations in pure tested functions, `decodeIfPresent` defaults for new fields, an undecodable file moved aside as `.bad`. SW-33: atomic writes.
- Model the settings as a pure value in KokoCore (border colour and width, inset), with the defaults-to-settings copy as a pure function from the three raw defaults values. The file I/O lives in KokoPlatform, like the runtime state file.
- Later Issues add templates (09) and hotkeys (11) to the same file; design the type so they are added fields, not a new file.
- ADR-0009 says the inset moves here when `settings.json` exists; update it. The focus border spec's "settings are read once" stays true (live apply comes with the Settings window).

- [x] Test first (SW-20): codec round trip; a missing file plus defaults values yields settings with those values; a missing file without defaults yields the built-in defaults; a corrupt file is moved to `.bad` and defaults are used.
- [x] koko reads the border and the inset from the file; the defaults keys are not read again once the file exists.
- [x] ADR-0009 updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/08-settings-json-replaces-the-defaults-keys`: koko reads the focus border and bar inset from `settings.json` (codec in KokoCore, LiveSettingsFile copies the defaults keys once, corrupt file set aside as `.bad`); ADR-0009 updated. Fix round after review 1: an unreadable file that cannot be set aside is kept untouched; test for the unwritable-folder path. Full suite at 17cda2b: exit 0, no failures. Reviews: round 1 APPROVED, round 2 APPROVED.
