# 08: settings.json replaces the defaults keys

**What to build:** User settings get their own file, `settings.json`, next to `state.json` (SW-34). On the first launch without it, koko copies the `focusBorderColor`, `focusBorderWidth` and `barTopInset` defaults keys into it once and reads only the file from then on. The focus border and the bar inset behave exactly as today, now read from the file.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- SW-35 applies: a top-level `schemaVersion`, decode the version first, step-by-step migrations in pure tested functions, `decodeIfPresent` defaults for new fields, an undecodable file moved aside as `.bad`. SW-33: atomic writes.
- Model the settings as a pure value in KokoCore (border colour and width, inset), with the defaults-to-settings copy as a pure function from the three raw defaults values. The file I/O lives in KokoPlatform, like the runtime state file.
- Later Issues add templates (09) and hotkeys (11) to the same file; design the type so they are added fields, not a new file.
- ADR-0009 says the inset moves here when `settings.json` exists; update it. The focus border spec's "settings are read once" stays true (live apply comes with the Settings window).

- [ ] Test first (SW-20): codec round trip; a missing file plus defaults values yields settings with those values; a missing file without defaults yields the built-in defaults; a corrupt file is moved to `.bad` and defaults are used.
- [ ] koko reads the border and the inset from the file; the defaults keys are not read again once the file exists.
- [ ] ADR-0009 updated.
- [ ] The typecheck check and the full suite pass.
