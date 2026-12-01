# 08 discovery: Escape cancels a variant name prompt

Reviewed at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. During a valid New variant or Rename variant prompt, the name panel and hotkey service read different state. Both variant fields reach the panel. Neither reaches the service's registration check. A registered global Escape still sends `.setBuildMode(false)`, which drops the prompt and closes the editing session. The button's Cancel action clears just the prompt. [Evidence](evidence.md) · [Independent validation](validation.md)

The source establishes the outstanding registration and the consequences of invoking its handler. Whether a physical key reaches Carbon while the prompt has focus needs a later owner check on macOS.

## Files that change

- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:80`, `wanted(of:)`. Supply `isNamingVariant: engine.isNamingVariant` and `renamingVariant: engine.renamingVariant` to the existing `NamePromptModel` initializer. The observable read at line 62 will then follow both fields, and `apply` will unregister the build-mode binding while either prompt is visible. Update the service comment at line 20 to cover a visible name prompt of any kind.
- `Tests/KokoPlatformTests/EngineHotkeyTests.swift:384`. Add the registry cases beside the workspace and template prompt tests. The suite already has the production build binding table, a trusted one-display Engine fixture, `FakeHotkeyRegistry`, and a bounded `waitUntil`.
- `docs/spec/build-mode-and-templates.md:25`. Extend the “Esc while a name prompt is open” entry with the two variant prompts and the resulting registry test names. Record separately whether a person has checked physical key delivery. Line 19's list of prompts that keep Esc free also gains the two variant prompts.

Re-checked against `b906a40c` (worktree base): every file:line above and below still holds. The stale-rename clear the invalidated-rename case relies on is `Sources/KokoPlatform/Engine/Engine.swift:461`.

Existing contracts used by the change:

- `Sources/KokoCore/NamePrompt/NamePromptModel.swift:53` already accepts both fields and rejects a missing workspace or an invalid rename index. `Sources/KokoSpaces/NamePromptController.swift:38` passes them. Keep this model as the service's visibility test.
- `Sources/KokoSpaces/NamePromptView.swift:64,130` attaches the cancel shortcut and dispatches it to `cancelNewVariant()` or `cancelRenameVariant()`. Each clears its own flag in `Sources/KokoPlatform/Engine/Engine+Variants.swift:50,76`.
- `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:14` defines the ordinary build-mode Escape. `Sources/KokoPlatform/Engine/Engine.swift:452` clears prompts when the desk leaves build mode. Those paths provide the control case.

## Plan (test first, one commit each)

1. **Cover both prompt lifecycles, then align the service with the panel.** Add one registry case per prompt. Give the existing fixture trust, wait for launch, start the event loop, enter build mode and wait for `.escape` to register. Capture the build display, workspace, variant names and active variant. In separate cases call `openNewVariant()` and `openRenameVariant(0)`. Verify the intended prompt is open. Wait for the registry to hold precisely `everyHotkey` while the prompt remains open. At the audited revision the global Escape registration survives. Then pass both fields inside `wanted(of:)`. For each case invoke the Engine cancel method used by the button. Require the prompt to close, its workspace and variants to equal the snapshot, and `.escape` to re-register. Press the registered global key through the fake after cancellation and require the desk to become normal. Finish the event loop.
2. **Cover an invalidated rename and document the boundary.** With two variants, open a rename for index 1, await release of Escape, then delete index 0 through the Engine. The surviving variant shifts to index 0. Verify the pending rename clears, the surviving name stays intact, the desk is still building, and Escape is registered again. The existing Engine fixture sequence is in `Tests/KokoPlatformTests/EngineVariantsTests.swift:291`. An invalid index passed to `openRenameVariant` must leave the registration active. Use the evidence of the new tests to update the spec.

Future implementation checks: `swift test --filter EngineHotkeyTests`, `swift test --filter EngineVariantsTests`, and `swift test --filter NamePromptModelTests`. Existing controls include workspace and template prompts, trust revocation and recording a hotkey in Settings. The first new assertion must fail before the implementation and pass afterwards.

## Defaults taken

- A focused variant name prompt owns Escape, matching its Cancel button. Once it closes, ordinary build mode owns Escape again. The archived audit named this issue at `.scratch/archived/modes-and-show-all/work/audit-findings.md:116`. Its spec at line 37 deferred the wider product decision about global Escape. This ticket adopts the narrow default for variant prompts, consistent with the fixed-values table in `docs/spec/build-mode-and-templates.md:254` and the existing workspace-rename precedent.
- Use the same `NamePromptModel` visibility evaluation as the controller, including its index validation and prompt precedence. A flag-only check would suppress the key for a rename which the panel cannot display.
- No other audit issue blocks this change. Keep the reducer, the public hotkey table and Carbon registration code outside the change.

## Risks / not done

- `FakeHotkeyRegistry.press` dispatches only a registered global handler. It cannot synthesize a local SwiftUI keypress. Future owner check: on the build display, type a disposable name in each variant prompt and press physical Escape. Verify the prompt closes, the build panel remains visible, and the original variant names and selection are intact. Press Escape again to close the panel.
- `presets-01` exercises New variant, then submits Add through Accessibility (`e2e/scenarios/presets/presets-01-review-layout.scenario.ts:381`). It provides a neighboring regression check. Neither prompt's Escape is exercised in that scenario.
- The broader policy for taking Escape from other apps, confirmation alerts and typing in the build panel's inline workspace-name field belongs to separate product work. No build, test, live scenario or hand check was run during discovery.
