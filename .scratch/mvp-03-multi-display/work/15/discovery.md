# Issue 15 discovery: the build panel and the name prompt open on their display

Base: main at b43fe99 (Issue 14 merged). Issue 14 (`work/14`) gave both models a `display`; this Issue only moves the AppKit placement and the smoke checks. Smoke shape as `work/09` (pointer.swift, `kk.switch(n, display=)`).

## Files that change

- New `Sources/KokoPlatform/Displays/PanelPlacement.swift`: pure `index(of:in:)` (a DisplayID -> the index of its screen among AppKit screen values, identified as `LiveDisplayProvider.currentDisplays` does: UUID-less screens left out, frames flipped with the first screen's height, `DisplayID.identify`; the first screen when none matches) and `topLeft(of:size:on:among:)` (build panel: centred, top 12 pt below `visibleFrame.maxY`; name prompt: centred, top a quarter down `visibleFrame`), plus a thin live overload over `NSScreen.screens`.
- `LiveDisplayProvider.swift:35` `uuid(of:)` goes from `private` to `static` (internal) so both read the UUID the same way.
- `BuildModePanelController.swift:24-49`: watch `BuildModePanelModel(...)?.display` instead of a Bool; `show(on:)` uses `PanelPlacement`.
- `NamePromptController.swift:69-74`: `show(_:)` places on `model.display`.
- New `Tests/KokoPlatformTests/PanelPlacementTests.swift`.
- Smoke: `ax.swift` (window `frame`), `kk.py` (`switch_and_wait(n, display=)`, `chosen_display()`, `bare_point`/`click_bare_desktop` moved from `displays.py:131-143`, `inside`, `free_roles`, `delete_shown_workspace(key)` replacing `delete_active_workspace` (only prompts.py used it)), `prompts.py`, `race.py`, `displays.py` (uses `kk.bare_point`), `smoke.sh` (usage, `main|other`).
- Docs: `docs/spec/build-mode-and-templates.md:41-47, :177, :193`; `docs/spec/workspaces.md:183, :201` (they say "until Issue 15").

## Plan

1. PanelPlacementTests (SW-20 rows, OwnerDisplays arrangement A in AppKit space, twin UUIDs, unknown id, UUID-less screen, empty list) red, then PanelPlacement green. Commit.
2. Controllers use it. Commit. 3. Smoke tooling, syntax-checked (`python3 -m py_compile`, `swiftc` for ax.swift, `sh -n`). Commit. 4. Spec docs. Commit; targeted checks.

## Defaults taken

- The display argument is `main` (default) or `other` (the display that is not main); `other` with one display exits 2.
- Roles stay Issue 03's (`kk.roles()`, read once). With `other`, the main display shows HOME, so `free_roles` first switches the AW to a role main does not show, main to the AW's old workspace, and puts both back at the end: then HOME's TextEdit and Calculator are AW windows.
- The fallback "main screen" is `NSScreen.screens.first` (the menu-bar screen), as MVP 02 and `LiveDisplayProvider` use, not `NSScreen.main` (the key window's).
- The Rename… prompt opened from the menu is not frame-checked (the criterion names the new-workspace prompt and the build panel).

## Risks

- Smoke checks cannot run here (need this build installed and two displays); the owner's manual check stays open.
- A display change while a panel is visible does not re-place it (unchanged from MVP 02).

## Retry

Branch rebased onto main at 4e210df (Issue 16 merged, no conflict). The code, smoke tooling and review findings (review.md, review-2.md, fixed in 0aeec62) are kept. Left: the spec's line references to `NamePromptController.swift` and `BuildModePanelController.swift:58` that 0aeec62 moved, displays.md's "until MVP 03 Issue 15" sentence, and the spec line on when an open prompt moves.
