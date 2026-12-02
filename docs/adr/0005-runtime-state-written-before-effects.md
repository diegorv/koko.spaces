# 5. Write the runtime state before any window moves, and recover at launch

Status: accepted

## Context

Parking moves windows almost entirely off-screen. In the PoC, which windows were parked and where they came from lived only in memory, so a crash left windows stranded. AeroSpace only re-centres windows on a clean quit, which a real crash skips.

## Decision

Keep the persistent fields of `WorkspaceState` in one JSON file in Application Support, including the desk, workspace membership, placements, parked windows’ last on-screen frames, the boot session ID and the clean-shutdown flag. During normal operation, write the new state atomically after the reducer returns and before carrying out its effects, so recovery has the frame it needs even if koko crashes immediately after parking a window. Debounce title-only changes. On clean quit, restore parked windows first, then record the desk to resume.

Run recovery at every launch, including after a clean quit. Re-match windows by live binding within the same boot session, resume the desk and rescue stray managed windows left off-screen. If the runtime file is unreadable, try to set it aside with a `.bad` suffix and start fresh. [MVP 01 Issue 12](../../.scratch/archived/mvp-01-one-display/issues/12-switching-survives-crashes-quits-and-stubborn-apps.md)

## Implementation

For normal events that change persisted state beyond titles, the Engine waits for the write attempt before dispatching window effects. On quit, it dispatches the restores, waits for the effects to finish, then attempts the clean-shutdown write. [Engine event handling](../../Sources/KokoPlatform/Engine/Engine.swift#L478-L512)

The implementation falls short of the decision’s durability requirement when a write fails. The writer logs the error and the Engine continues dispatching effects. If koko parks a window and crashes before a later successful write, the file can lack that window’s latest frame or workspace membership. [Runtime state writer](../../Sources/KokoPlatform/Engine/Engine+RuntimeState.swift#L71-L100) · [Write failure and recovery](../spec/persistence-and-recovery.md#a-write-that-fails)

## Consequences

- One file, one schema version, step-by-step migrations in tested pure functions.
- Recovery runs when koko next starts.
