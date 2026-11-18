# 8. Copy MIT code from Plonk and AeroSpace, with attribution

Status: accepted

## Context

Plonk (MIT, © 2026 ostapondo) already has tested zone geometry, an Accessibility wrapper, display identity helpers, a zone overlay, an event tap and a zone editor. AeroSpace (MIT, © 2023 Nikita Bobko) has the parking technique, corner choice, frame-setting details and the private window-id header. Rewriting these from scratch would cost weeks and re-discover known bugs. LayoutKeeper is GPL-3.0, so it may inform ideas but no code may be copied from it.

## Decision

Copy selected files or functions from Plonk and AeroSpace, then tidy them to koko's standards (Swift 6 isolation, koko vocabulary, no Plonk Config, localization or HTTP leftovers, comments rewritten in koko terms). Copy from the original Plonk tree, which has the tests, and port the tests with the code. Keep each project's copyright line and MIT permission text in a third-party notices file at the repo root. Do not carry over Plonk's AppDelegate god object, global Config, localization system, settings window, desk memory or launcher-as-switching-engine.

## Consequences

- MVP 01 starts with Plonk's ported geometry tests (zone geometry, templates, gaps, fractions), which double as the first proof that the test setup works. The zone layout editing tests come with the MVP 04 editor.
- Each copy ticket names its source and lists what was removed.
- The notices file must be updated whenever new code is copied.
