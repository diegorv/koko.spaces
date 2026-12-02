# 08. Escape cancels a variant name prompt while the workspace stays in build mode

**Status:** ready-for-human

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

- [x] In build mode with default bindings and either valid variant prompt open, ordinary configured hotkeys remain registered and the global Escape is released.
- [x] Cancel closes each prompt, preserves the variant names, selection, workspace and build display, and restores the Escape registration. A subsequent global Escape leaves build mode.
- [x] Removing a variant that invalidates an open rename restores Escape to the still-open build session. Attempting a rename with an invalid index leaves Escape available.
- [x] Existing workspace and template prompt, recording and trust controls retain their behavior. The spec distinguishes the fake-registry assertions from the physical-key check.
- [ ] At owner sign-off, verify that a physical Escape cancels each focused prompt while the build panel stays open ([manual check 26](../../../docs/manual-checks.md#26-escape-in-the-variant-name-prompts)). The catalogue scenario below covers the neighboring Add flow through AX. It does not press Escape in either prompt.

E2E: presets-01

## Comments

- Static discovery only. No tests, builds, E2E or manual keypresses were run. The prior audit deferred the broader global Escape policy. This issue specifies the narrow behavior of the two variant name prompts.

- 2026-11-30, branch `issue/08-variant-prompt-escape`: docs(bug-audit): re-check Issue 08 discovery against the worktree; test: cover Esc registration during the variant name prompts; fix: leave Esc to the variant name prompts in build mode; docs(spec): Esc cancels the variant name prompts in build mode; docs(bug-audit): review Issue 08; docs(spec): list the variant prompts under Esc while building and refresh HotkeyService citations. Deliver: shipped without a re-review: docs/spec/build-mode-and-templates.md, docs/spec/menu-bar-and-login.md, docs/spec/send-and-hotkeys.md, docs/spec/workspaces.md. Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit. Both are fixed in d4ccac08, which changes docs only. - Finding 1 (minor), fixed: the "Esc while building" entry at docs/spec/send-and-hotkeys.md:203 now lists New variant… and a variant's Rename… among the prompts that keep Esc unregistered. The Evidence line at :205 now cites the three new EngineHotkeyTests variant tests. - Finding 2 (nit, docs only), fixed: the HotkeyService.swift line ranges now match the file at HEAD. The review named docs/spec/workspaces.md:51 and :109, and docs/spec/send-and-hotkeys.md:58, :66, :82, :197, :205, :213 and :221. I fixed those and also the same stale ranges at send-and-hotkeys.md:74, build-mode-and-templates.md:23 and :277, and menu-bar-and-login.md:108. Checks: e2e spec-anchor tests (presets, scenario-list, fixtures) exited 0 with 64 passed. Not re-checked: the Swift typecheck and tests, because no Swift file changed after the review. The owner's hand check of a physical Esc in each variant prompt is still not done. Tests: exit=0 at d4ccac08 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/bug-audit-2026-11-30/08-deliver.log). Reviews: round 1: APPROVED (.scratch/bug-audit-2026-11-30/work/08/review.md, by claude).

- 2026-12-02. The [implementation review](../work/08/review.md) records 27 passing hotkey tests, including all three variant regressions. `presets-01` covers the Add flow through accessibility actions. The owner check remains open on macOS. In both New variant and Rename variant, press physical Escape with the name field focused. Verify that the prompt closes and the build panel stays open on the same display with the original workspace, variant names and selection. Press Escape again to leave build mode.
