# 15: Revoked Accessibility refuses unavailable window actions

**What to build:** Window-moving user actions cannot change the desk's membership or visibility after Accessibility is revoked, including actions from a still-open build panel, an existing confirmation or the event queue.

**Files:** .scratch/audit-hardening/issues/15-revoked-trust-refuses-window-actions.md, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+Trust.swift, Sources/KokoPlatform/Engine/Engine+Settings.swift, Sources/KokoPlatform/Engine/Engine+Menu.swift, Sources/KokoPlatform/Engine/Engine+Variants.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoSpaces/BuildModePanelView.swift, Sources/KokoSpaces/DeleteConfirmation.swift, Sources/KokoSpaces/VariantDeleteConfirmation.swift, Sources/KokoSpaces/SettingsWindowView.swift, Tests/KokoPlatformTests/EngineTrustTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/EngineSettingsTests.swift, Tests/KokoPlatformTests/EngineMenuTests.swift, Tests/KokoPlatformTests/EngineVariantsTests.swift, Tests/KokoPlatformTests/EngineTemplatesTests.swift, Tests/KokoPlatformTests/EngineEffectsTests.swift, docs/spec/permissions-and-setup.md, docs/spec/build-mode-and-templates.md, docs/spec/menu-bar-and-login.md

**Blocked by:** none

**Status:** wontfix

**Priority:** P2

## Evidence and scope

Gather remains available after revocation and can mark a parked window shown while its restore is dropped. A Delete confirmation opened while trusted can likewise pass its desk-currentness check after revocation. Regrant deliberately does not replay dropped effects; keep that policy rather than adding automatic repair.

Related contracts: permissions/setup and mvp-01-hardening Issue 03. The ordinary Delete controls are already disabled when untrusted; the missing execution-time check is essential.

## Scheduling and scope limits

Second product round: revocation is uncommon but persisted desk divergence is real. Keep report-only regrant; no replay or repair project.

## Acceptance criteria

- [ ] Reproduce Gather with a seated app in a hidden workspace, revoke trust, invoke the action and verify membership, visibility, placements and persisted desk remain unchanged.
- [ ] Open a destructive confirmation while trusted, revoke before confirming, and refuse its window-moving mutation even when its target is otherwise still current.
- [ ] Recheck availability when queued user intents execute; hiding/disabling UI alone does not satisfy this requirement.
- [ ] Cover related movement-producing build/template/variant actions through their actual admission routes, with user-visible refusal consistent with existing unavailable-action behavior.
- [ ] Preserve harmless naming/storage edits, reads, Done and the existing explicit Quit policy. Settings edits that cause movement must not silently mutate the desk through the same bypass.
- [ ] Preserve existing CLI trust refusal and report-only regrant behavior. Do not introduce automatic replay or repair on regrant.
- [ ] Test accepted actions while trusted and refusals while untrusted with fake services, including persistence assertions rather than only checking zero window calls.

## Manual checks

- Follow [Accessibility grant, revocation and re-grant](../../../docs/manual-checks.md#6-the-accessibility-grant-revocation-and-re-grant), adding the open Gather panel and already-open destructive confirmation cases above. This needs the owner to change the macOS permission; fake-service regressions remain the implementation checks.

## Comments

- 2026-11-26: Owner-requested prioritization review; audit-hardening number 15 retained. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-28: closed as wontfix by the owner and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
