# 02 evidence: the active profile during startup

Source inspected at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. A completed observation can reach the running event loop while the trusted launch task is suspended. The reducer discards that event, but the Engine still replaces a saved profile name with the initial nil value. The interleaving is reachable by inspection. Its frequency and manifestation on a real Mac are unmeasured.

## Expected behavior

The active profile belongs to settings. At launch, exactly one matching external display profile may supersede the saved name. Built-in-only, zero-match and ambiguous-match configurations keep the last active selection. See `GLOSSARY.md:125`, `.scratch/archived/display-profiles/issues/02-automatic-profile-choice.md:13` and `Sources/KokoCore/Displays/DisplayProfile.swift:59`. The transient copy in `WorkspaceState` starts empty on each process launch and is excluded from runtime persistence (`WorkspaceState.swift:80,187`). ADR-0002 separates reducer decisions from Engine I/O.

## From startup to the wrong write

1. `Sources/KokoSpaces/KokoSpacesApp.swift:57-66` supplies the observation service, loaded settings, and a real `LiveSettingsFile.save` closure. `Engine.swift:28,213` constructs a fresh state alongside the populated settings. For a selected profile named `home`, the two values are initially nil and `home`.
2. `Engine.start()` starts the serial queue and installs trust callbacks (`Engine.swift:247-256,345-350`). The first trusted reading starts every service before calling `launchOnce()` (`Engine+Trust.swift:19-25`). The launch task awaits mirror preparation, a runtime read, and a separate window-system observation (`Engine+Launch.swift:22-34`, `Engine+VariantRecovery.swift:44-52`).
3. A workspace launch/hide/wake notification or screen-parameter change received in that interval reaches `LiveObservationTriggers.swift:46-68,101-108`. Its independent `requestScan()` task may finish first and enqueue `.observed` (`Engine+Observing.swift:68-84`). This path requires no polling tick, accessibility mutation or interaction with the Settings window.
4. The reducer discards `.observed` before launch (`WorkspaceState+Handle.swift:26-30`). After persistence of the unchanged state, `Engine.swift:485-499` checks only the event type and whether core and settings differ. It assigns nil to `settings.activeProfile` and calls `writeSettings([.activeProfile])`.
5. `Engine+Settings.swift:260-291` captures the settings value before awaiting any previous write or startup mirror preparation. Those waits can delay disk I/O while leaving the nil value in memory. When successful, the production writer merges the field into the current file (`LiveSettingsFile.swift:94-103`, `SettingsField.swift:41`). `UserSettings+Codable.swift:96` omits a nil active profile key. Saved profile definitions and their saved arrangements remain intact.
6. Once the launch task resumes, it constructs `profilesEvent` from the current settings (`Engine+Launch.swift:31-39`, `Engine+Settings.swift:185-186`). The reducer sets its choice to the event's nil before trying automatic selection (`WorkspaceState+Handle.swift:164-167`). Built-in-only or ambiguous monitors produce no choice. The user must select a profile again to access the profile-specific slots and saved arrangements. A successful settings write carries the loss into the next launch.

## Counterexamples and existing coverage

- The serial Engine queue preserves submission order. Its consumer starts before the asynchronous launch submits its batch, allowing an earlier scan to enter the queue first. The launch code submits all four events in one actor turn. The relevant boundary is **before that batch**.
- The periodic window-ID check requires a previous observation and a changed ID list (`Engine+Observing.swift:135-147`). A fresh notification supplies the independent trigger. With no early scan the saved name survives. With a unique external match automatic selection can mask the loss. Failed disk I/O can limit the loss to the current session.
- `Tests/KokoPlatformTests/EngineProfilesTests.swift:29-42,141-164` covers persisted selection on relaunch but its helper starts with empty services and waits for the launch task and queue before returning. `EngineObservingTests.swift:28-52` exercises competing scans after launch. Neither orders a normal scan ahead of the launch observation.
- The existing suspended-observation seam in `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:67-88` allows a deterministic queue order in a future test without modifying the runtime reader. Hold launch observation 0, request scan 1, release scan 1 alone, await its handling and the queued settings writes, then release 0. Seed the on-disk file with the selected profile and assert the disk plus core plus settings after launch. A test that waits for launch before injecting the scan misses the bug.

## Implementation boundary

Gate the existing Engine profile synchronization on a launched workspace state as well as the existing event type and value mismatch. This preserves intentional pre-grant Settings edits and automatic selection when the launch's first profiles event runs. Existing readers, scans, queue ordering and variant-recovery writes can retain their behavior. A stronger alternative is to publish the reducer's profile choice explicitly, but this expands the affected API. Guarding all settings writes before launch would also block legitimate Settings changes and would leave the in-memory overwrite in place.

This issue has no correctness dependency on duplicate-workspace recovery (04). Both look at startup, but this failure accepts a valid runtime file or an absent one. No application, build, test or E2E command was run for this evidence.
