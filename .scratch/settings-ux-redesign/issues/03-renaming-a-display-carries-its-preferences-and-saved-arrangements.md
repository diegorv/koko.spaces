# 03: Renaming a display carries its preferences and saved arrangements

**What to build:** A profile change that renames a slot rule in a profile, `koko display-rule rename <profile> <slot> <new slot>` for the CLI. The profile's preferred displays that name the old slot name the new one. Its saved arrangements whose combination holds the old slot are re-keyed with the new combination, and their `shown` entries keyed by the old slot use the new one. The other profiles are untouched.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: on the new Displays page (Issue 06) a named display's name is an editable field. The owner chose on 2026-11-30 that a rename loses nothing.
- Add it as a `ProfileChange` case beside `addRule` and `removeRule`, resolved by the same resolver the CLI and the window use (`CommandResolver.resolveProfileChange`).
- Refusals, with the CLI's wording style: the profile or the slot does not exist; the new name is blank, is `built-in` or `unclassified`, or is another rule's slot in that profile (compared without case, as slots are).
- Saved arrangements live in the runtime state and preferred displays in `settings.json`, so the Engine writes both. Follow how `koko profile remove` already deletes a profile's saved arrangements from the state and the settings together.
- A combination is its slots sorted and joined by commas, so a re-keyed combination is re-sorted. Two saved arrangements cannot collide, since the new slot is refused when it already exists.
- Update `docs/spec/cli.md`, `docs/spec/displays.md` and the `koko` skill (`skills/koko`) for the new command.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first: in `home`, renaming `Alienware` to `Mesa` makes the AW2724HF `Mesa`, turns the preference `2 → Alienware` into `2 → Mesa`, and re-keys `Alienware,built-in` to `Mesa,built-in`, whose shown map names `Mesa`.
- [ ] Test first: another profile's rule, preferences and saved arrangements with `Alienware` stay as they were.
- [ ] Test first: each refusal above, with its message.
- [ ] The CLI command round-trips through the Engine and both files; docs and the skill updated.
- [ ] The typecheck check and the full suite pass.

## Comments
