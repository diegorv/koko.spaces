# 09: Save the zones as your own template

**What to build:** In build mode, "Save as template…" asks for a name and saves the active workspace's zones on the main display as a template. Your templates appear in the panel after the seven built-in ones and apply exactly like them.

**Blocked by:** 08

**Status:** resolved

**Notes:**

- A template is a name plus zones; built-in zones are proportional, so a saved one stores the zones relative to the display's visible frame and applies on any display size.
- Zones only, no apps (owner decision). Main display only, as everything in MVP 02.
- Stored in `settings.json` as a list; adding the field follows SW-35 (decodeIfPresent, empty by default).
- The name prompt pattern exists (new workspace, Rename…); reuse it rather than a new dialog. A blank name is refused, as for workspaces. Duplicate names are allowed or refused: pick one and say which in the panel.
- Preview tiles in the panel are 56×36 pt; a long list of templates must still fit (scroll or wrap).

- [x] Test first (SW-20): saving proportional zones from a layout, applying a saved template gives the same layout on another display size, the codec round trip with templates.
- [x] Manual check after install: save a layout, switch workspace, apply it there.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/09-save-the-zones-as-your-own-template`: "Save as template…" in the build-mode panel saves the active workspace's zones (proportional to the main display's visible frame) to `settings.json` under a name; user templates are listed after the seven built-ins and apply like them. Fix round: saving a template keeps hand edits to `settings.json`, and its name prompt closes with build mode. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full suite at 6020028 `swift test` exit 0 (185 tests in 33 suites and 388 tests in 48 suites, no failures). Reviews: round 1 APPROVED, round 2 APPROVED. Owner manual check still open: save a layout, switch workspace, apply it there; also check that more than 28 templates scroll in the panel, that a first template's row appears while the panel is open, and that Rename… then Save as template… shows the right caption.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): applied 60 / 40 on workspace 1, saved it with Save as template…; it was written to `settings.json` and its tile appeared after the built-ins while the panel was open; applied on another workspace it gave the same zones. Once, the name typed into the prompt was appended to the pre-filled "Workspace 1" instead of replacing it (the pre-filled name was not selected); the template Rename prompt showed it selected. More than 28 templates scrolling was not checked.
