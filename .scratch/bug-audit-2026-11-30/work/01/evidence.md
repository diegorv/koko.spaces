# 01 evidence: a Remove confirmation can target the wrong profile

Inspected commit `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. Both Settings remove controls discard a profile name that the user sees in a destructive confirmation. The Engine resolves the remaining combination against the profile active when its queue processes the request. No runtime reproduction was performed for this investigation.

## Contract and evidence

`GLOSSARY.md:107,126,130` defines a saved arrangement by its profile and monitor combination. Two profiles can independently own `built-in`. `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:522-527` names the profile in the confirmation detail and says that profile will forget its saved layout. `.scratch/archived/settings-profiles-ui/issues/05-saved-arrangements.md:9-17` requires confirmation and places each control in the active profile.

| Step | Code path | Result |
| --- | --- | --- |
| Open Remove in A | `Sources/KokoSpaces/DisplaysPageView.swift:257-262,303-309` | The connected row and the Other Saved Arrangements list both capture A and the raw combination. The latter can legitimately refer to a disconnected combination. |
| Keep the alert open | `DisplaysPageView.swift:33,203-220,271-276` | SwiftUI holds the confirmation as view state. Its detail continues to identify A. The code has no active-profile change handler that invalidates the confirmation. |
| Select B externally | `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:146` and `Engine+Settings.swift:93-113` | A CLI profile change resolves on the Engine loop and sends the new active profile to the reducer. This requires an already configured B and a successful profile change. |
| Confirm Remove | `DisplaysPageView.swift:287-289,403-409` | Pattern matching drops A. The asynchronous Settings action sends `.remove(combination: ...)` with no original profile. |
| Resolve against B | `Engine+Settings.swift:148-161,179-182`, `Sources/KokoPlatform/Engine/Engine+Command.swift:21-40`, `Sources/KokoCore/Command/CommandResolver.swift:983-988,1021-1033` | The resolver looks up B's saved arrangement for the named combination. If B owns it, the resolution succeeds and emits `removeArrangement`. |
| Delete and persist | `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:172-173`, `WorkspaceState+SavedArrangements.swift:47-53`, `Tests/KokoPlatformTests/EngineArrangementTests.swift:193-219` | The reducer removes B's entry, dropping B's dictionary if empty. The Engine's established behavior writes saved-arrangement removal to `state.json`. A's entry remains. No window-move effect is emitted. |

## Reachability and defenses

- The shortest case uses one built-in display and the same raw key under two profiles. Give the profiles distinguishable saved workspaces. With A's alert open, let a profile change to B finish before confirming. State after confirmation should preserve both lists and the desk when the prompt is stale. Inspect the saved arrangements before any quit-time save could create a fresh entry.
- With B missing that key the existing resolver returns a usage error. With no profile it returns a refusal. Both prevent deletion in those cases. A single-profile test misses the bug.
- A change of *connected combination* within the same active profile is a different case. Users can explicitly remove a disconnected save from the list. Preserve the originally named raw key and allow the removal if the key still exists under that profile.
- `DisplaysPageView.swift:278-285` rechecks the Replace confirmation in the view. The older feature review flagged Replace, and its manual follow-up recorded a lid change with the modal open. The same report covers Remove under a stable profile only (`.scratch/archived/settings-profiles-ui/issues/05-saved-arrangements.md:35-36`). Whether this exact SwiftUI alert stays visible across an external profile switch is unverified. A request already launched by the view can independently cross a queued profile change.
- `EngineArrangementTests.swift:199-220` covers ordinary removal. `SavedArrangementTests.swift:355` deletes an entire profile and checks that another profile survives. Neither assertion exercises the original profile of a saved-arrangement confirmation.

## Implementation boundary

Pass the captured profile through both Settings controls to a Settings-specific Engine operation or an optional precondition on its existing command path. Compare it with `state.activeProfile` inside the queued resolver before constructing a removal event (`Engine+Settings.swift:159`, `Engine+Command.swift:21-40`, `Engine.swift:343-354`). On mismatch, return the existing in-place refusal path naming the old target. The unresolved UI timing then cannot change any other profile's record. An early view check alone leaves the asynchronous hop at `DisplaysPageView.swift:405` and the mutation queue between validation and deletion.

The CLI's existing `arrangement remove` intentionally uses the active profile. The core reducer and command wire format can keep their current behavior. A desk-wide revision precondition would also reject unrelated workspace activity. If A is removed and a different profile is later created under the same name, profiles currently have no durable identifier that distinguishes those generations. That scenario is separate from the A-to-B defect documented here.
