# 06 evidence: applying an arrangement with a missing variant

Source baseline: `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. Static inspection supports the report for explicit Apply. Automatic restore shares the defect whenever the workspace assigned to a display after hotplug differs from its saved target. No app, build, test, or E2E scenario was run.

## Behavior and entry points

`docs/spec/displays.md:43` and the contract at `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:99-102` say that a saved workspace whose variant has been deleted or renamed is skipped, its slot keeps the workspace currently shown, and the HUD names the skipped entry. Each display must continue showing one workspace, and a workspace can appear on at most one display (`docs/adr/0010-a-workspace-per-display.md:17`). The saved name identifies the variant. Its saved numerical index can become stale when an earlier variant is removed (`Sources/KokoCore/Displays/SavedWorkspace.swift:1-9`).

- The CLI resolves an apply for the active profile and connected combination and emits `.applyArrangement` (`Sources/KokoCore/Command/CommandResolver.swift:945-952,970-983`). The Settings Apply button uses this action (`Sources/KokoSpaces/DisplaysPageView.swift:247-249`). The reducer dispatches it at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:170-171`.
- A save captures each slot's shown workspace, and each workspace's active variant name, index and arrangement (`WorkspaceState+SavedArrangements.swift:31-43`). When the CLI creates the save, it also requires at least one tracked window (`CommandResolver.swift:957-962`).
- Explicit apply calls `restore(saved)`, reasserts every display, and finally announces the skipped entries (`WorkspaceState+SavedArrangements.swift:63-67`). Automatic restore finds the saved arrangement for the new combination after adopting and assigning displays, before applying moves (`WorkspaceState+Observed.swift:115-121,222-225,308` and `WorkspaceState+SavedArrangements.swift:77-81`).

## What actually changes

1. Start with an active profile and one connected display showing W1, which has two variants. Save with the second active. Remove or rename that variant, then show W2. Apply the saved arrangement on the same display. No corrupt or hand-edited files are required.
2. `restore(_:)` checks whether W1 exists but does not yet resolve its saved variant. It writes W2 to `desk.previous`, W1 to `desk.shown`, and clears `desk.held` for the display (`WorkspaceState+SavedArrangements.swift:105-120`).
3. `endModes(changing:)` consumes the changed-display list before variant validation. A build session on that display ends and its workspace name prompt closes (`WorkspaceState+SavedArrangements.swift:122`, `WorkspaceState+Switch.swift:62-67`, `WorkspaceState+BuildMode.swift:66-69`). Ordinary apply already ends Show All as part of reasserting the desk (`WorkspaceState+DisplayChange.swift:204-208`).
4. The layout loop finds W1 but cannot find the saved variant by name. It appends the skipped warning without reverting the earlier mutations (`WorkspaceState+SavedArrangements.swift:141-152`). The next reassert uses the changed desk, and may park a window belonging to W2 or redirect focus if that window had the keyboard (`WorkspaceState+DisplayChange.swift:197-212`). The reducer's mapping and warning follow directly from the code. Visible AX effects require eligible windows and a functioning window system.

## A valid slot can also change a skipped slot

Save A→W1 and B→W2, then swap them so A shows W2 and B shows W1. Delete W1's saved variant. Simply skipping A leaves a second path: restoring B→W2 takes W2 from A. At `WorkspaceState+SavedArrangements.swift:112-116` the conditional exchange puts W1 onto A, clears its held value, and marks A changed. This violates the same retention promise even if the invalid slot appears last in display iteration order. The combination of skip retention and unique visible workspace ownership makes B's requested assignment impossible in this example.

Protect A's current assignment before processing either slot. Skip any transfer that would take a workspace from a protected display. An unrelated valid destination whose target is available can continue to restore. Distinguish a blocked display reassignment from applying a valid saved layout to its workspace, since every saved workspace, including hidden workspaces, has its own layout entry.

## Existing defenses and implementation boundary

- A deleted workspace already fails the direct existence guard. A missing variant passes it because its workspace still exists. A missing save causes explicit apply to return with no effects. A valid saved variant whose index changed is matched by exact name (`WorkspaceState+SavedArrangements.swift:63-66,106-110,146-153`).
- `Tests/KokoCoreTests/SavedArrangementTests.swift:189-209` verifies the warning, surviving variant and layout after replug. It omits the explicit switch to W2 and does not assert the shown map. Tests at lines 211, 316 and 334 cover index shifts, deleted workspaces and an all-valid swap. None combines invalid variant identity with a valid slot claiming its current workspace.
- The archived display-profiles review already fixed numerical-index lookup. Its Issue 03 review 2 records the deleted-variant case and the index-shift regression (`.scratch/archived/display-profiles/work/03/review-2.md:14,28-32`). Preserve name-based lookup and the warning order.
- Keep the production change in `WorkspaceState+SavedArrangements.restore(_:)`. Resolve each saved entry by workspace ID and exact variant name before mutating `desk`, collect failures in saved order, and determine protected slot assignments from the initial shown map. The move pass can then skip direct and indirect conflicts. Reuse the resolved entries for layouts and preserve current placement filtering, remembered positions, and variant activation (`WorkspaceState+SavedArrangements.swift:154-160`).
- The core contract explicitly mentions a warning for each missing workspace or variant. It does not require a new HUD warning for a valid slot blocked by the protected occupant. A minimal fix keeps the documented warnings and prioritizes the explicit promise to preserve the skipped slot. Issue 05 concerns saved-combination keys and has a separate fixture and failure condition.
