# 12: The missing-apps HUD has an Open button

**What to build:** the HUD of UX-17, "Chrome and Slack missing — Open": discreet, fading after a few seconds, and clicking Open sends `openMissingApps(WorkspaceID)` (Issue 04). The core's offer carries bundle ids; the names, the text and the drawing live in the platform (owner decision D4).

- **The text.** A pure function next to the HUD, Sources/KokoPlatform/HUD/MissingAppsText.swift, as `ProbeText` sits next to the debug probes (Sources/KokoPlatform/Debug/ProbeText.swift, tested by ProbeTextTests). It joins the names: "Chrome missing", "Chrome and Slack missing", and for three or more, commas with a final "and". The names come from the Engine's injected `appName` (Engine.swift:44-45; the live lookup reads the running app, else the app bundle's display name, Sources/KokoSpaces/KokoSpacesApp.swift:90-105); an app with no name shows its bundle id.
- **The seam.** `HUD` (Sources/KokoPlatform/HUD/HUD.swift:3-6) gains one call: show a message with one action, given as a title and a closure run when it is clicked. `FakeHUD` (Tests/KokoPlatformTests/Support/FakeHUD.swift) records the message and the action title and lets a test click the action. `LiveHUD` and `FakeHUD` are the only conformers.
- **The panel.** `LiveHUD` (Sources/KokoPlatform/HUD/LiveHUD.swift) ignores the mouse today (:59) and fades after 2.2 s (:11). For a message with an action it takes clicks on its button, stays non-activating (`.nonactivatingPanel`, :55) so a click does not bring koko to the front, and fades after a duration of its own (UX-17, "a few seconds"; a tuning value the release gate judges). A newer message replaces it and cancels its fade, as today (:27-38); a plain announcement after it is click-through again.
- **Dispatch.** The dispatcher shows the offer where it shows an announcement, at once and on no lane (EffectDispatcher.swift:151-155), in place of Issue 04's log line: it builds the text with `appName` and passes a closure that sends `openMissingApps` for the offer's workspace. The Engine hands `appName` and its `send` (Engine.swift:164-166) to the dispatcher where it makes it (:137-138).

**Files:** Sources/KokoPlatform/HUD/HUD.swift, Sources/KokoPlatform/HUD/LiveHUD.swift, Sources/KokoPlatform/HUD/MissingAppsText.swift, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Sources/KokoPlatform/Engine/Engine.swift, Tests/KokoPlatformTests/MissingAppsTextTests.swift, Tests/KokoPlatformTests/Support/FakeHUD.swift, Tests/KokoPlatformTests/EngineMissingAppsOfferTests.swift

**Files, in detail:**
- Sources/KokoPlatform/HUD/HUD.swift, Sources/KokoPlatform/HUD/LiveHUD.swift, Sources/KokoPlatform/HUD/MissingAppsText.swift (new)
- Sources/KokoPlatform/Engine/EffectDispatcher.swift, Sources/KokoPlatform/Engine/Engine.swift
- Tests/KokoPlatformTests/MissingAppsTextTests.swift (new), Tests/KokoPlatformTests/Support/FakeHUD.swift, Tests/KokoPlatformTests/EngineMissingAppsOfferTests.swift (new)

**Blocked by:** 04

**Status:** ready-for-agent

**Notes:**

- The reducer re-checks a click (Issue 04): only a workspace that is still active and still has missing members with no claim gets launches. So an offer that lingers after the user switches away (D4's accepted glitch, about as long as the offer's fade) does nothing wrong when clicked. A longer fade for an offer lengthens that linger.
- The two direct HUD calls that are not effects stay as they are: the grant tip (Engine+Trust.swift:24) and the debug probes (Sources/KokoPlatform/Debug/DebugProbes.swift:57-126).
- A HUD message for a failed launch, if the owner wants one, is Issue 11's (its Q-X): it is a plain announcement and needs no action.
- MVP 03 Issue 04's "Arrange" HUD reuses Issue 04's offer effect case and this Issue's seam (a message with one action), so the seam names no missing apps.
- Issue 11 also edits Engine.swift and EffectDispatcher.swift (the batch hand-off at Engine.swift:236-246). Both Issues may run at once; the edits sit in different places.
- How the panel looks, where it sits, whether a click activates koko and how long it stays are checked by hand (SW-24, release gate item 3); no criterion depends on them.
- **Test first**: the text function as a table test (SW-20), then the Engine tests with `FakeHUD`. Run them and see them fail before the change. Every existing test passes unchanged; if one must be edited, stop and report.

**Open for the owner:**

- **Triage picks, standing unless overruled:**
  - Three or more apps read "Chrome, Slack and Notes missing"; UX-17 shows two names only.
  - The text lives in KokoPlatform, next to the HUD, since the platform writes the names (D4); the proposal had it in KokoCore.

**Rules:** SW-15, SW-17, SW-20, SW-22, SW-29, SW-30, SW-42; UX-17.

- [ ] A table test for the text: one, two and three apps, and an app with no name, which shows its bundle id.
- [ ] An Engine test: an offer for two missing apps shows "Chrome and Slack missing" with an "Open" action on the fake HUD; clicking it sends `openMissingApps` for that workspace (seen through `didHandle`, Engine.swift:97-100).
- [ ] An Engine test: with the fake window system holding its calls (`holdsCalls`), the offer of a switch's batch is on the fake HUD before any of the switch's moves is carried out.
- [ ] The existing HUD tests pass unchanged (EngineTrustTests, EngineHotkeyTests, DebugProbesTests).
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: split out of the old Issue 04 (D8): this Issue is the HUD's Open button; the offer effect and the Open event are Issue 04's.
- 2026-11-19, triage: plan Q4 (D4, option A): a switch's batch may carry one HUD effect, a structured case, and the platform writes the app names; a click on Open sends an event that the reducer re-checks. A HUD message is shown at once, on no lane. Known, accepted glitch: an offer may linger about 2 s after the user switches away.
