# 09 discovery: Cancel after a new display takes the last hidden workspace

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, start with one display A and an empty W1. New Workspace puts provisional W2 on A. Attach a previously unseen B before answering the name prompt. The automatic assignment gives B the empty W1. Cancel now has no hidden destination and returns before clearing the prompt. The state still satisfies the one-workspace-per-display invariant. Physical hotplug and panel behavior were not exercised. [Source trace](evidence.md) · [Independent validation](validation.md)

The historical no-op was intentional. Archived `modes-and-show-all/work/02/discovery.md:27` describes it when the owner has explicitly shown the previous workspace elsewhere. The new-display path reaches the same branch without an owner switch. `docs/spec/workspaces.md:57` describes removing the provisional workspace and releasing its number. It also permits returning to a different hidden workspace when the previous one is already shown. [Prior discovery](../../../archived/modes-and-show-all/work/02/discovery.md) · [Prior Delete fix](../../../archived/modes-and-show-all/work/02/review.md)

## Files that change

- `Tests/KokoCoreTests/NewWorkspaceTests.swift` uses real `.newWorkspace`, `.observed` and `.cancelNewWorkspace` events. Extend the existing cancel and number-reuse cases around lines 192–265 with a hotplug and a settled observation containing a newly opened window.
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:145–202` owns workspace allocation and cancellation. Add a last fallback to `cancelNewWorkspace()` after validating that the open prompt belongs to the workspace shown on the build display. Update the comment that documents the exhausted-destination no-op.
- `docs/spec/workspaces.md` records the fallback priority, its effect on the build display, and how to verify that Cancel releases the provisional number.

## Plan (test first, one commit each)

1. **Reproduce the exhausted destination and make Cancel complete.** Start with `Fixtures.launchedState()` on A, no apps or profiles. Save W1's ID, send `.newWorkspace`, save W2's ID and number. Send `.observed` with `Fixtures.mainDisplay` and `Fixtures.sideDisplay`. Assert B shows W1 and A still shows W2, then call `.cancelNewWorkspace`. The current guard at line 178 leaves W2 and the prompt in place. The fixed result must remove W2, clear `namePrompt`, return to `.normal`, clear `buildDisplay` and A's previous, and focus A. B must still show W1. A must show a fresh W3. Check invariants after every event. For an empty desk require `.activateKoko` at the end. Check a second Cancel is inert and the next New Workspace reuses W2's number with a fresh ID.

   Keep the initial prompt/build/created-workspace validity checks before any allocation. Select the hidden previous, otherwise `lowestHiddenWorkspace()`, otherwise call `mintWorkspace()` once. Mint before removing W2 so its number remains available to the next new workspace. Resolve **both** array indices from stable workspace IDs after choosing the destination. `mintWorkspace()` inserts by number, so an index captured before the insertion can now identify another workspace. Reuse the existing transfer, cleanup, reassert and focus path.

2. **Cover a joined window and insertion order.** In the same topology let Notes open on A while W2 is provisional. Use a settled `.observed` with a Notes window of known frame. Capture its window key, member ID and frame before Cancel. Verify that W3 has the same member and live window with a free placement at that frame on A, that B still shows W1, and that no effect parks the Notes window. Add a fixture with a numbering hole below the provisional workspace's number at Cancel time, so minting inserts before its old array index. Assert the exact IDs retained and removed. Run the existing hidden-previous and lowest-hidden fallback tests as controls during implementation.

3. **Document the behavior and verify the ordinary path.** State the destination priority and that a fresh workspace is created only when a valid Cancel has exhausted hidden workspaces. Inspect the normal cancel, fallback and topology suites. Future targeted unit checks are `swift test --filter NewWorkspaceTests`, `swift test --filter OtherDisplayWorkspaceTests`, and `swift test --filter BuildModeOnAnotherDisplayTests`. Existing owner sign-off uses `quick, day-02`. Step `day02.c9` presses Cancel on a fixed desktop. The new reducer test supplies the missing monitor-attachment event.

## Defaults taken

- Allocate at the point of explicit cancellation. The Delete precedent protects the build display's previous workspace when a peer requests deletion, and can refuse that action if the only destination is reserved. A physically attached display always needs a workspace. Reserving W1 while choosing B's workspace changes B on the **confirm** path too. It also needs exceptions for a returning or saved assignment and cannot repair a valid prompt whose last destination was already consumed. The cancel-time fallback keeps the peer's assignment and handles all three cases once the prompt remains valid. ADR-0010 already permits minting an empty workspace to fill a display.
- This intentionally changes the historical no-op for a valid prompt with zero hidden workspaces, including after an explicit peer switch. Cancel preserves that switch and ends the prompt on its own display. The guard for a missing or stale prompt still returns without minting anything.
- Use the existing minting policy above nine numbered workspaces. A fresh fallback can be unnumbered. Creating W3 before deleting W2 preserves normal name, number and identity allocation. The success criterion is the identity of the removed workspace and availability of its number, even when the overall count does not fall.

## Risks / not done

- The source proves the reducer path. The owner has not exercised physical hotplug with the panel open for this audit. `day-02` does not attach a display while the prompt is open.
- A lost build display already ends the prompt in `WorkspaceState+DisplayChange.swift:63–81`. Saved arrangements can also end modes. A stale Cancel in either case must allocate nothing.
- No prerequisite from the other audit issues. The fix belongs to the cancel path. Cross-workspace cleanup of numbered rules and preferences, general display assignment rules, and the CLI's unprompted `koko new` are separate behaviors.
