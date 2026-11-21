# 09: Save the zones as your own template

**What to build:** In build mode, "Save as template…" asks for a name and saves the active workspace's zones on the main display as a template. Your templates appear in the panel after the seven built-in ones and apply exactly like them.

**Blocked by:** 08

**Status:** ready-for-agent

**Notes:**

- A template is a name plus zones; built-in zones are proportional, so a saved one stores the zones relative to the display's visible frame and applies on any display size.
- Zones only, no apps (owner decision). Main display only, as everything in MVP 02.
- Stored in `settings.json` as a list; adding the field follows SW-35 (decodeIfPresent, empty by default).
- The name prompt pattern exists (new workspace, Rename…); reuse it rather than a new dialog. A blank name is refused, as for workspaces. Duplicate names are allowed or refused: pick one and say which in the panel.
- Preview tiles in the panel are 56×36 pt; a long list of templates must still fit (scroll or wrap).

- [ ] Test first (SW-20): saving proportional zones from a layout, applying a saved template gives the same layout on another display size, the codec round trip with templates.
- [ ] Manual check after install: save a layout, switch workspace, apply it there.
- [ ] The typecheck check and the full suite pass.
