# 01 discovery: bind Remove to the profile named in the confirmation

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, both Remove buttons capture the active profile and the raw combination. The alert names that profile, then its Remove branch drops it. The Engine interprets the combination in whichever profile is active when the mutation runs. If A and B both own the same key, confirming A's alert after switching to B can delete B's saved layout and persist the deletion. Inspect the two records before quitting because a quit can save a new arrangement.

The profile and combination together identify a saved arrangement in `GLOSSARY.md:107`. The source confirms the target mismatch. Whether macOS keeps this particular alert visible across an external profile change has not been observed. The asynchronous handoff still needs to validate a confirmation submitted before an already queued change is handled. See the [source trace](evidence.md) and [regression design](validation.md).

## Files that change

- `Sources/KokoSpaces/DisplaysPageView.swift:257,287,303,403` captures both targets. Pass the captured profile and raw combination through the shared Remove confirmation and its asynchronous call. Keep the originating control so any refusal appears beside the relevant row.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:148,159,179` owns the Settings wrapper and `arrangementReply`. Carry an expected profile from the Remove button into the resolver closure submitted to `commandReply`. Compare that value with the closure's `state.activeProfile` before calling `CommandResolver.resolveArrangement`. If the comparison fails, return a refusal explaining that the profile changed, and produce no events.
- `Tests/KokoPlatformTests/EngineArrangementTests.swift:50,71,193,301` provides an in-process CLI helper, a fake runtime file and the Settings model. Add the two-profile regression and the disconnected-combination control here.
- `docs/manual-checks.md:539`, check 16, gains the profile change with a Remove confirmation pending. The check already covers the normal arrangement controls.

## Plan (test first, one commit each)

1. **Bind the Settings mutation to its confirmed owner.** First add a failing Engine regression using two profiles with the same DELL slot rule. Save the connected combination in A and B through the test fixture. Switch back to A and capture the Settings target exactly as the alert does. Switch to B through the in-process CLI path and retain both current saved-arrangement maps and the displayed workspace map. Submit the delayed confirmation. On the current path, capturing only the combination yields success and removes B's entry. Introduce the expected-profile argument and validate it inside the queued resolver. Require a refusal, identical maps in memory and in the decoded fake runtime file after `writing` settles, and identical displayed workspaces. The error path must precede any save or removal side effects.
2. **Wire both controls and preserve legitimate removals.** Add a same-profile control for an already disconnected combination in the Other Saved Arrangements list. Also confirm the connected arrangement under A with B owning the same combination. Require that each successful action drops exactly the named record and still returns success. Retain the existing in-process CLI remove case, which targets the active profile. Then pass the profile captured by `ArrangementConfirmation.remove` through the view helper for both rows. Record the manual check for a stale alert, Cancel, and the stable-profile cases. The future targeted unit check is `swift test --filter EngineArrangementTests`.

## Defaults taken

- On an A-to-B switch, preserve both records and require a fresh confirmation. This follows the archived stale-Replace decision in `.scratch/archived/settings-profiles-ui/issues/05-saved-arrangements.md:35`.
- Check identity on the Engine's serial loop. A guard in SwiftUI alone would precede the view's `Task` and the queued mutation. A global revision check would also refuse unrelated desk changes.
- Accept the captured raw combination even when disconnected. Membership in the confirmed profile determines which record may be removed. Existing lookup handles an entry already removed or renamed.
- Use the existing refusal channel for Settings. Ordinary CLI removals retain their current active-profile behavior. The existing command request, disk schema and reducer already support that behavior.
- No other issue blocks implementation. Issue 05 changes the encoding of combination keys. Use a simple shared key for these fixtures so the two fixes can land independently.

## Risks / not done

- A profile recreated later under the same name has no durable generation ID. This issue covers changes between distinct active profile names.
- The archive records a Replace alert surviving a display change, not a Remove alert surviving a profile change. In the future owner check, record whether the alert survives or dismisses. In either case, inspect the saved list in both profiles. A dismissed alert can protect the UI path while the Engine test covers an action already queued.
- The owner-run `displays-01` scenario covers neighboring display behavior. It does not exercise this confirmation. The in-process test and manual check 16 provide the specific evidence.
- Discovery was static. Unit, desktop, and E2E checks above are proposed implementation and sign-off work.
