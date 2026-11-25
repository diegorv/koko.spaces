# 10: Rename and overwrite your templates

**What to build:** In build mode, each of your templates (not the built-in ones) can be renamed and overwritten with the active workspace's current zones.

**Blocked by:** 09

**Status:** resolved

**Notes:**

- The owner chose rename and overwrite; deleting your templates was not asked for. If the panel ends up with a context menu per tile, delete is one more row, but only add it if the owner agrees.
- Overwrite replaces the zones and keeps the name; ask for confirmation, since it cannot be undone.
- Built-in templates are never renamed or overwritten.

- [x] Test first (SW-20): rename and overwrite as pure functions on the settings value; built-ins are refused.
- [x] Manual check after install: rename a template, overwrite it, apply it.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/10-rename-and-overwrite-your-templates`: rename and overwrite for your templates as pure functions on the settings value (built-ins refused), wired into the Engine and a per-tile context menu in build mode with confirmation before overwrite. Fix round: the template to rename is found ignoring case (38f3c81, with a test). Tests: full suite (`swift test`) at 38f3c81 exit 0, 0 failures; typecheck and lint exit 0. Reviews: round 1 APPROVED, round 2 APPROVED. Manual check after install is still the owner's.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): Control-click on the tile offers Rename… and Overwrite with These Zones…; renaming was written to `settings.json`; overwrite asked for confirmation and stored the active zones (Thirds); applying the template on workspace 1 gave Thirds. The test template was removed from `settings.json` afterwards.
