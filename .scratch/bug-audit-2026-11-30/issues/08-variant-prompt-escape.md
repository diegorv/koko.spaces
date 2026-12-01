# 08. Escape cancels a variant name prompt while the workspace stays in build mode

**Status:** ready-for-agent

**Blocked by:** none
Priority: P2 (medium)

## Problem

Creating or renaming a variant leaves the global build-mode Escape registered. If macOS delivers the key to that binding, the Engine ends build mode and the prompt disappears with the panel. Both prompts already offer a Cancel button with a local Escape shortcut.

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, the controller reads both variant fields (`NamePromptController.swift:38`), while the registration check omits both (`HotkeyService.swift:85`). The same mismatch was recorded in the archived modes-and-show-all audit. Read the [discovery](../work/08/discovery.md), [source evidence](../work/08/evidence.md) and [independent validation](../work/08/validation.md).

## Expected behavior

Escape in a focused New variant or Rename variant prompt performs Cancel. The user continues editing the same workspace on the same display with the same variants and selection. A subsequent Escape outside a prompt leaves build mode.

## Affected files

- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift` — include the variant prompt fields when observing desired registrations.
- `Tests/KokoPlatformTests/EngineHotkeyTests.swift` — exercise both prompt lifecycles and an invalidated rename with the existing registry fake.
- `docs/spec/build-mode-and-templates.md` — describe the variant prompt behavior and cite its registry coverage.

## Acceptance criteria

- [ ] In build mode with default bindings and either valid variant prompt open, ordinary configured hotkeys remain registered and the global Escape is released.
- [ ] Cancel closes each prompt, preserves the variant names, selection, workspace and build display, and restores the Escape registration. A subsequent global Escape leaves build mode.
- [ ] Removing a variant that invalidates an open rename restores Escape to the still-open build session. Attempting a rename with an invalid index leaves Escape available.
- [ ] Existing workspace and template prompt, recording and trust controls retain their behavior. The spec distinguishes the fake-registry assertions from the physical-key check.
- [ ] At owner sign-off, verify that a physical Escape cancels each focused prompt while the build panel stays open. The catalogue scenario below covers the neighboring Add flow through AX. It does not press Escape in either prompt.

E2E: presets-01

## Comments

- Static discovery only. No tests, builds, E2E or manual keypresses were run. The prior audit deferred the broader global Escape policy. This issue specifies the narrow behavior of the two variant name prompts.
