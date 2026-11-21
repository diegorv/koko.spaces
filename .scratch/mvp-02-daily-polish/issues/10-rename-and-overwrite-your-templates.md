# 10: Rename and overwrite your templates

**What to build:** In build mode, each of your templates (not the built-in ones) can be renamed and overwritten with the active workspace's current zones.

**Blocked by:** 09

**Status:** ready-for-agent

**Notes:**

- The owner chose rename and overwrite; deleting your templates was not asked for. If the panel ends up with a context menu per tile, delete is one more row, but only add it if the owner agrees.
- Overwrite replaces the zones and keeps the name; ask for confirmation, since it cannot be undone.
- Built-in templates are never renamed or overwritten.

- [ ] Test first (SW-20): rename and overwrite as pure functions on the settings value; built-ins are refused.
- [ ] Manual check after install: rename a template, overwrite it, apply it.
- [ ] The typecheck check and the full suite pass.
