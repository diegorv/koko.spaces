# 5. Write the runtime state before any window moves, and recover at launch

Status: accepted

## Context

Parking moves windows almost entirely off-screen. In the PoC, which windows were parked and where they came from lived only in memory, so a crash left windows stranded. AeroSpace only re-centres windows on a clean quit, which a real crash skips.

## Decision

The whole `WorkspaceState` (workspaces, members, placements, parked windows with their last on-screen frames, the desk, the boot session id and a clean-shutdown flag) is persisted as one JSON file in Application Support. The Engine writes it atomically (temp file, then rename) after the reducer returns and before it carries out any effect. Changes that move no window (title refreshes) are written debounced. At every launch, after a clean quit as well as after a crash (MVP 01 Issue 12), the Engine runs crash recovery: re-match windows by live binding (same boot session only), resume the desk (idempotent park and restore), and rescue any managed window that sits off-screen but is not known to be parked. The clean-shutdown flag only relaxes an invariant check at launch. On a clean quit koko unparks every window, then records the desk it should resume. An unreadable file is moved aside with a `.bad` suffix and koko starts fresh rather than crashing.

## Consequences

- A crash at any point leaves a file that describes every parked window.
- One file, one schema version, step-by-step migrations in tested pure functions.
- Recovery needs koko to start again; it cannot help while koko is not running.
