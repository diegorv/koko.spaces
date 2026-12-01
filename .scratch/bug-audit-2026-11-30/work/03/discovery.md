# 03 discovery: keep workspace membership when CoreGraphics cannot list windows

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, the full CoreGraphics reader turns a nil `CGWindowListCopyWindowInfo` answer into an empty array (`Sources/KokoPlatform/WindowSystem/WindowListReader.swift:12`). On a launched, unlocked desk with a main display, the reducer then treats every tracked window as gone and removes its keys, members and placements (`WorkspaceState+Observed.swift:127-145`); the loss is written to state.json. A same-boot relaunch with that empty list also drops saved bindings (`WorkspaceState+Relaunch.swift:69`). How often macOS returns nil is unknown.

This is the **lean** version, chosen by the owner: a failed read is never handed to the core. It does not add a retry state machine, quit/trust coordination for a pending launch, or destruction-cache handling. See [evidence](evidence.md), [independent validation](validation.md) and [issue 03](../../issues/03-unavailable-window-inventory.md); where they go beyond this file, they are deferred, not required.

## Files that change

- `Sources/KokoPlatform/WindowSystem/WindowListReader.swift`: `entries()` returns `[WindowListEntry]?`, nil when `CGWindowListCopyWindowInfo` returns nil or does not bridge to `[[String: Any]]`. A present empty array stays `[]` (a real, successful empty list). Put the nil-vs-array decision in a small pure function so it is unit-testable. `onScreenEntries()` is unchanged.
- `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:12,16` and `LiveWindowSystem.swift:24,76`: `observe(...)` returns `Observation?` and `windowIDs()` returns `Set<UInt32>?`, nil when the full list is nil. On nil, `observe` returns before any AX read or other side work.
- `Sources/KokoPlatform/Engine/Engine+Observing.swift`:
  - `observeNow()` returns `Observation?`.
  - `requestScan`: on nil, clear `isScanInFlight`, send nothing to the core, keep the pending activation (`activationAfterScan` and friends) for the next good scan, and set `observedWindowIDs` so the next window-id check tick asks for a scan again (for example to an empty set once launched; check that this does not loop when the real list is empty too).
  - `checkWindowList`: nil IDs mean "no answer this tick": return without asking for a scan.
- `Sources/KokoPlatform/Engine/Engine+Launch.swift`: if the launch observation is nil, wait `windowListCheckInterval` on the engine's scheduler and read again, until a read succeeds. Stop waiting (and set `launching = nil`, as the untrusted branch already does) when trust is revoked, so the next grant launches. Nothing is sent to the core and nothing is written while waiting.
- `Sources/KokoPlatform/Debug/DebugProbes.swift:109`: on nil, report "window list unavailable" and move no window.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift`: let a test script a nil answer for the next `observe` and for `windowIDs`. Existing tests keep their successful fixtures.

## Plan (test first, one commit each)

1. Reader: unit tests for the pure function: nil → nil, empty array → `[]`, a normal row, a row missing its id (skipped, as today). Make `entries()` optional and update `LiveWindowSystem` and the protocol.
2. Failed scan keeps the desk: in `EngineObservingTests` (trusted, one display), track Terminal 11 in a zone of workspace A and Notes 21 in workspace B; script one nil `observe`; request a scan. Keys, members, placements and parked state are unchanged; no window effect and no runtime write. The next window-id tick asks for a scan; it succeeds and nothing was lost. Controls: a successful *empty* observation still removes both windows; a successful one without Notes removes only Notes.
3. Launch waits for a valid read: in `EngineRelaunchResolutionTests`, seed a runtime file with saved bindings; script nil for the first launch observation. No `launched` is sent and state.json bytes are unchanged; after the scheduler advances one interval and the read succeeds, launch restores the saved bindings. Revoking trust while waiting stops the wait; the next grant launches.
4. Debug probe: nil read reports unavailable and issues no move (`DebugProbesTests`).

Focused checks: `scripts/test-file.sh` on `WindowListReaderTests`, `EngineObservingTests`, `EngineRelaunchResolutionTests`, `DebugProbesTests`; `ObservedTests` and `RelaunchTests` stay green as controls.

## Defaults taken

- Nil means only "the top-level CG query failed". Malformed rows, AX timeouts and the on-screen pointer query keep their current behaviour.
- A failed read never reaches KokoCore. The core and the runtime schema do not change.
- Keep issue 02's `state.isLaunched` guard in `Engine.swift` when touching launch code.

## Deferred (not this Issue)

A dedicated pending-scan flag and retry on equal IDs beyond what step 2 needs, carrying AX destruction evidence across a failed read, quit-while-launch-waits handling beyond "nothing is written while waiting" (check it; if quitting while waiting writes state.json, guard that one write and note it), and lifecycle invalidation across revoke/regrant beyond step 3. Write a follow-up Issue if they show up in practice.

## Risks / not done

A healthy desktop never returns nil, so only the fake-boundary tests exercise this path. Static discovery; nothing was run.

## Build notes (re-checked at `c4da727e`)

- The file:line references above still hold. Issue 02's guard is `state.isLaunched` at `Engine.swift:498` (profile choice); launch code does not touch it.
- Fake: `FakeWindowSystem.observe` keeps its non-optional form, which about 35 test call sites use to build observations; the protocol witness returning `Observation?` is a second overload marked `@_disfavoredOverload` (test code only), so no existing call site changes. One counter, `unavailableObservations`, fails the next protocol observations; `windowIDs` is not scripted, so the window-id check ticks never consume a failure meant for a scan or the launch (the nil `windowIDs` guard has no test).
- Launch wait: the launch task awaits one `windowListCheckInterval` on the engine scheduler between reads; after each wait it re-checks trust and, revoked, sets `launching = nil` and returns, so the next grant starts a fresh launch (as the existing revoked-before-scan branch does). A grant that lands before the wait ends finds `launching` set and the waiting launch continues.
- Quit while launch waits: covered by a test that state.json stays unwritten.
