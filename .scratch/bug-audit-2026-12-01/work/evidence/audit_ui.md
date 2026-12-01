# UI, hotkeys and bar bridge audit

Revision `8a893529923ce3ef7d343f73a1893a4cae272249`.

## High impact — confirmed Replace can overwrite a different profile's saved arrangement

A user can permanently lose every saved placement in profile B's layout for one monitor combination while confirming Replace for A. Requires a profile or display change queued ahead of the confirmation. A slow state write is one realistic way for a queued change to remain pending when the user clicks. No damaged file or user-entered invalid data is required.

1. Save a layout in B. Use A on the same monitors, create a different variant or arrangement, save in A and open Replace in Settings.
2. While A's saved combination is still visible, queue a switch to B. Confirm Replace before the Engine has processed the switch. The alert guard passes in A.
3. The switch runs first. Replace then saves the current desk over B's entry. Its previous layout is lost and persisted. The correct outcome is to refuse the stale operation, preserving both entries and avoiding changes to app rules.

`Sources/KokoSpaces/DisplaysPageView.swift:278–285` compares the combination and profile **before** submitting bare `.save`. Its helper at `403–408` creates a `Task`. `Sources/KokoPlatform/Engine/Engine+Settings.swift:146–167` resolves against current state after queuing. `Sources/KokoCore/Command/CommandResolver.swift:956–968` emits an unscoped save. `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:30–52` chooses the active profile and combination and replaces the previous full entry. A successful save can also merge app rules; a refused confirmation should do neither.

`AuditUIReplaceConfirmationTests.swift` in this audit directory is a fake Engine regression. It starts with B's default variant, saves a distinct `Writing` variant in A, performs the UI's pre-submit comparison with a B switch queued ahead and calls the Settings API actually used by the button. It expects B's saved variant to remain `Variant 1`. The root coordinator owns execution of the Swift tests. The test uses an ordinary queued `displayProfilesChanged` event, the event emitted by profile selection. It models the button's guard and the Engine action, without opening a native alert.

Prior coverage: `.scratch/bug-audit-2026-11-30/issues/01-arrangement-removal-profile.md` covers only Remove and explicitly permits disconnected combinations, while Replace must require the connected combination to match too. The archived Settings Issue 05 hand check confirmed protection if a display change had **already finished** when the owner confirmed. This does not cover a queued change. Fix the Replace path at Engine mutation resolution by carrying both strings captured when the alert opened and validating them before updating rules or emitting save. Add stale-profile, stale-combination and valid same-target checks. The status-menu Save and the initial Settings Save also send an unscoped action; avoid overwriting B if a previously unsaved entry was shown to the user. `quick, displays-01` covers adjacent desk workflows; add the deterministic regression for the actual race.

## Independently corroborated — destructive variant deletion after the index shifts

The build panel checks the selected workspace, variant index and name after the modal but submits just `index` and `display` (`Sources/KokoSpaces/VariantDeleteConfirmation.swift:17–27`). `Engine.swift:259–267,345–351` drains requests and events in FIFO order. A pending successful CLI removal of an earlier variant shifts the index (`CommandResolver.swift:680`). The next `.deleteVariant` removes the wrong variant and its placements (`WorkspaceState+Variants.swift:196–199,247–252`). The archived CLI-evolution Issue 12 covers changes that have run when the confirm guard evaluates. The drag/zone reviewer independently supplied the regression and owns this finding.

## Coverage and exclusions

Reviewed Settings Workspaces/Displays editing and destructive controls, status menu, build and name prompts, SwiftUI recorder, shortcut validation and global registration, focus border model and panel ordering, snapshot and switch URL bridge. Existing guards reject command-only/unmodified typing shortcuts and resolve the selected workspace through a stable ID on the workspace rename, renumber and app-add paths. Known focus-border layering issues and Escape handling already have repository audits. No additional high-impact defect was verified in those paths.

A lower-priority consistency issue is that a focus-only snapshot publishes after `writing` completes without carrying its success value (`Engine+RuntimeState.swift:48–56`), exposing a newer read-only bar snapshot after a failed state write. The bar snapshot never restores runtime state, so this was excluded from severe tickets. The native menu and modal timing and the window server were not exercised on a live desktop.
