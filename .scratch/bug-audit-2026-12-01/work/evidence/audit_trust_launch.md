# Startup, shutdown, trust and login lifecycle audit

Reviewed commit `8a893529923ce3ef7d343f73a1893a4cae272249`.

## P1 — A running unbundled copy fails to exclude a second desk manager

Start an unbundled Koko instance from SwiftPM, then start the installed application or another unbundled instance in the same login session. Both use the same application-support directory. If both hold Accessibility trust, they can move the same windows and overwrite each other's saved workspaces and arrangements. A later save or quit by the older process can overwrite newer desk changes. Even when a second copy cannot bind the command socket, its Engine remains running. This requires the unbundled copy to be launched first. The common case where the installed copy is running first already works.

**Observed result.** The isolated probe compiled the production instance detector and launch gate with Swift 6.4.2 and launched two unbundled, windowless processes. Each used the same generated audit namespace for the gate. The first initialized NSApplication and stayed alive while the second entered. The expected rejection of the second process failed. Both processes reported `admitted=1 bundle=nil registered=nil`. No Koko instance was started, no AX calls were made, and the probe never opened the user's state files. `python3 tmp/audit-2026-12-01/trust-probe/run.py` exited 1 at the expected assertion. The duplicate admission is directly reproduced. The competing saves follow from the production composition, and were not attempted on user data.

**Cause.** Koko chooses its installed bundle identifier as a fallback for an unbundled process. This sets its storage and lookup names, but does not register a bundle identifier for that process with LaunchServices. The detector only finds processes publicly registered under the identifier. After admission, the Engine starts before the app attempts to acquire the command socket. A live socket makes the socket server return false, and the composition root ignores the return. See `Sources/KokoSpaces/KokoSpacesMain.swift:12`, `Sources/KokoPlatform/Launch/LiveInstanceDetector.swift:17`, `Sources/KokoPlatform/Launch/SingleInstance.swift:14`, `Sources/KokoSpaces/KokoSpacesApp.swift:40`, `:57`, `:91`, `:99`, and `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift:146`.

**Fix and regression.** Acquire an atomic per-user ownership claim for the effective workspace-storage identity before reading settings, opening the Engine or touching the desk. Keep ownership for the process lifetime and preserve the second copy's show-request behavior. Tests should start two isolated processes, hold the first open, verify that the other cannot start, then exit or terminate the first and verify that a replacement can start. Cover unbundled-first and bundled-first launch order. The existing `SingleInstanceTests` injects a Boolean and cannot distinguish which real processes the detector sees. No dependency on another ticket identified.

**Deduplication.** The archived MVP-01 Issue 09 review noticed the reverse order, an unbundled copy starting after the installed copy. Its fix assigned the fallback used today and explicitly verified only that direction in `.scratch/archived/mvp-01-one-display/work/09/review-2.md`. No active ticket found for the unbundled-first failure. The single-instance guarantee is described in `docs/spec/menu-bar-and-login.md:154`.

## Other paths reviewed

- Launch sequencing across trust changes, initial scan retries, AX grant polling, regrant behavior, observation cancellation, login-item registration/status and shutdown timeouts.
- Building/Gather mutations after trust revocation already have an owner-closed `wontfix` ticket in `.scratch/outdated/audit-hardening-15-revoked-trust-refuses-window-actions.md`. Quit after revocation, and non-repair on regrant, are already documented behavior.
- Checked the speculative concurrent-first-launch timing race, platform timeout failures and login-item approval. No additional independent P1 was established on these paths.
- Locked launch and the reliability of persisted runtime state were referred to the persistence audit owner to avoid duplicate tickets.
