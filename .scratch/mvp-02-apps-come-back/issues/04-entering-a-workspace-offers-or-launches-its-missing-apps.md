# 04: Entering a workspace offers or launches its missing apps

**What to build:** the core half of UX-17 and of UX-9's reopen ([spec](../spec.md) stories 3-5; E17 option C). On entering a workspace with missing members, the reducer plans what happens. Nothing in this Issue moves a window.

- **Show policy:** the entering batch carries one HUD effect, a new structured case, for example `offer(.missingApps(workspace: WorkspaceID, apps: [BundleID]))`: the workspace and the bundle ids of its missing members' apps, in member-id order, each app once. It is not a wider `announce(String)`: the platform writes the app names (Issue 12). A click on Open sends a new event, `openMissingApps(WorkspaceID)` (working name), which the reducer re-checks: when that workspace is still the active one and still has missing members with no claim, it plans their launches as reopen does; otherwise nothing changes.
- **Reopen policy:** the launches are planned on entering, with no offer.
- **Forget policy:** nothing is planned (Issue 01 makes no missing member under forget; whether a workspace switched to forget keeps the missing members it had is Issue 01's question (e), and nothing is planned either way).
- **Planning a launch:** one `launch(BundleID)` effect per app and one claim per missing member of that app. An app that already has a live claim gets no second `launch` effect: its newly planned members get claims, and the launch already planned serves them (SW-12, written as a core rule).
- **The claim** (GLOSSARY "Claim") is transient, like `drag`: a new `WorkspaceState` field, `launchClaims` (working name), keyed by member id, naming the app's bundle id. It stays out of `CodingKeys` (WorkspaceState.swift:66-68; the doc comment at :62-64 names it with the other transient fields), is reset in relaunch next to them (WorkspaceState+Relaunch.swift:29-33), and is stripped in `persistedPart` (RuntimeStateChange.swift:22-28), so a claim change alone writes nothing. Issue 10 adds the pid and the window.
- **A new invariant:** every claim names a missing member of an existing workspace (Sources/KokoCore/Workspace/Invariant.swift, WorkspaceState+Invariants.swift). Issue 10 widens it once a claim can hold a window.
- **Ends of a claim, in this Issue:** `launchFailed(BundleID)` (the launcher threw) and `launchGaveUp(BundleID)` (about 20 s after the launch started, or on a revocation), both sent by the Engine (Issue 11), end every claim of that app, and the members stay missing. A member dropped with its workspace (`delete`, `cancelNewWorkspace`) loses its claim. A member filled by Issue 02's title match loses its claim too, since a claim here holds no window; Issue 10 replaces that end: the claim stays, records the window and lives until `launchFinished` or the give-up (D5). A member forgotten by its ✕ loses its claim in `memberRemoved`, built and tested by Issue 13 when this Issue has landed before it, else by Issue 14. A launch that succeeds sends no event: the claim learns its pid from an observation (Issue 10).
- **Entering:** every way the desk lands on a workspace goes through `switchDesk(to:)` (WorkspaceState+Switch.swift:22-30) except `cancelNewWorkspace`, which sets the desk itself (:79-82). The offer and the launches are planned there, for the paths Q-F counts. `switchDesk` callers: `switchTo` (:15-18; the hotkey, the menu and the URL), `switchTo(number:)` (WorkspaceState+Send.swift:4-9), activation branch 4 (WorkspaceState+Activated.swift:45-47), `delete` of the active workspace (WorkspaceState+Delete.swift:45-46) and a comeback (WorkspaceState+Observed.swift:213-217). A switch to the active workspace re-asserts the desk (Switch.swift:26).
- **Effect order:** the doc comment of `Effect` (Effect.swift:3-6) becomes, word for word: "In one batch every restore comes first, then every park, then the focus, then at most one HUD message; a batch that moves nothing may hold one alone. A HUD message is shown at once, on no lane." It gains one sentence for this Issue's other new effect: "A launch comes after the focus and before the HUD message."
- **Platform until Issues 11 and 12 land:** the dispatcher handles the new cases (SW-40) by logging them and doing nothing else: `enqueue` (EffectDispatcher.swift:151-155), `carryOut` (:182-197) and the `binding`, `window` and `movedWindow` helpers (:209-232), where they are no-window cases. `RandomEngineRun.call(for:)` (Tests/KokoPlatformTests/Support/RandomEngineRun.swift:548-555) maps them to nil, so the write-before-call check (:572-603) is unchanged.

**Files:** Sources/KokoCore/Events/Effect.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState.swift, Sources/KokoCore/Workspace/LaunchClaim.swift, Sources/KokoCore/Workspace/WorkspaceState+Launch.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift, Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift, Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift, Sources/KokoCore/Workspace/Invariant.swift, Sources/KokoCore/RuntimeState/RuntimeStateChange.swift, Sources/KokoPlatform/Engine/EffectDispatcher.swift, GLOSSARY.md, Tests/KokoCoreTests/LaunchPlannerTests.swift, Tests/KokoCoreTests/InvariantTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift

**Files, in detail:**
- Sources/KokoCore/Events/Effect.swift, Sources/KokoCore/Events/Event.swift
- Sources/KokoCore/Workspace/WorkspaceState.swift, Sources/KokoCore/Workspace/LaunchClaim.swift (new)
- Sources/KokoCore/Workspace/WorkspaceState+Launch.swift (new: the planner, the Open re-check and the claim ends)
- Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, WorkspaceState+Switch.swift, WorkspaceState+Relaunch.swift, WorkspaceState+Membership.swift, WorkspaceState+Delete.swift, WorkspaceState+Invariants.swift, Invariant.swift
- Sources/KokoCore/RuntimeState/RuntimeStateChange.swift
- Sources/KokoPlatform/Engine/EffectDispatcher.swift (log only)
- GLOSSARY.md (the Effect entry, :217-219, gains "launch an app")
- Tests/KokoCoreTests/LaunchPlannerTests.swift (new), Tests/KokoCoreTests/InvariantTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift
- Tests/KokoCoreTests/RandomSequenceTests.swift (exhaustive switches only), Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift (`call(for:)` only)

**Blocked by:** 02

**Status:** needs-info

**Notes:**

- Why needs-info: Q-F and Q-G below change what the reducer plans and two criteria. Once both are answered, this Issue is ready-for-agent.
- Where things are at 010992d:
  - The only announcement the core returns is "No workspace n" (WorkspaceState+Send.swift:5-6, 31-33, 75-78); it stays a lone `announce`.
  - The dispatcher shows an announcement at once, on no lane (EffectDispatcher.swift:16, 151-155), so an offer in a switch's batch shows as the switch's moves start.
  - `persistedPart` strips only drag, eligibility and the focused window today (RuntimeStateChange.swift:22-28). The precedent for the codec test and the no-change test is RuntimeStateCodecTests.swift:160-175 (the focused window).
  - `delete` and `cancelNewWorkspace` move only members with a window (WorkspaceState+Delete.swift:33; WorkspaceState+Switch.swift:69), so a missing member is dropped with its workspace (Issue 01, owner decision D2); its claim goes with it.
  - The random run's `persisted` (RandomEngineRun.swift:538-546) need not list the claims: its checks compare through `runtimeStateChange` (:590, :619-620), which strips them.
- RandomSequenceTests.swift:143-148 counts a `switchToNumber` batch holding an `.announce` as a missing number. The offer is a case of its own, so that count is unchanged; only the exhaustive switches (:101-105, :107 onward, :294-297) gain the new cases. If any count or assertion there must change, stop and report.
- `zoneFilled(from:)`, which the old text of this Issue and spec:39 list, is not used by Issues 04, 10, 11 or 12. The fill it described is Issue 02's; Issue 05's place event takes its name or replaces it (Issue 05's text).
- Issue 15 keeps a member left on another display out of the offer and the launches while its app runs, written against this planner. Issue 14's "+" pick of an app launches through this planner and needs a member to hold its claim (its own question).
- **Test first**, in KokoCore with fake states: `(state, event) -> (state, effects)` inline, invariants after every step (SW-23), table tests where rows share a shape (SW-20). Run them and see them fail before the change.

**Open for the owner:**

- **Q-F. Which ways into a workspace count as entering** (the offer under show, the launches under reopen)? Each path is a yes or a no, and the table test follows the answer.
  - The hotkey, the menu and the URL (`switchTo`, `switchTo(number:)`): the plain reading of stories 3 and 5.
  - Activation branch 4, ⌘Tab or the Dock to a parked window of another workspace: counting it offers or launches apps when the user reached for one window.
  - A comeback switch, a left-alone window of another workspace coming back (WorkspaceState+Observed.swift:205-220): counting it offers or launches with no hotkey pressed.
  - `delete` of the active workspace and `cancelNewWorkspace`: the desk lands on another workspace as a side effect.
  - A switch to the active workspace (a re-assert, Switch.swift:26): counting it lets the hotkey bring the offer back or retry the launches; not counting it shows the offer only on a change of workspace.
  - koko's own launch and relaunch with the active workspace missing apps: counting it means, under reopen, koko launches apps by itself at login; under show, the offer appears at login.
- **Q-G. A missing member whose app is running again** (its new window matched no title and joined the active workspace as a new member).
  - (a) Offer and launch it like any missing member. Opening a running app reuses it (`createsNewApplicationInstance` defaults to NO); whether it opens a window then was not checked, so the claim may wait for the give-up (about 20 s) with nothing visible, and while it lives the app's activations switch nothing (owner decision D5, Issue 10), so a ⌘Tab to that app bounces back for those seconds. Under show, the HUD offers an app that is running. No new state.
  - (b) Keep it out of the offer and the launches while its app runs. The core then needs the running apps' bundle ids, for example a transient set refreshed by each observation (`ObservedApp.bundleID`, Sources/KokoCore/Events/ObservedApp.swift:3), since a switch event carries no observation. Issue 15's rule for a member left on another display stays its own. If Issue 15's question on what "its app runs" means is also answered (b), the two describe the same running-apps state: the first of Issues 04 and 15 to run builds that field and the other reuses it.
- **Triage picks, standing unless overruled:**
  - One `launch` per app with a live claim (above). With a claim living until its window's re-check (D5), a member planned while another member's window of that app is already bound gets no launch and ends at the give-up. The other way: plan a `launch` whenever an app has a member with no window yet, and let the Engine's queue run it.
  - A stale Open click (its workspace is no longer active) does nothing. The other way: launch for that workspace; the window is then bound and parked (D5).
  - A launch comes after the focus and before the HUD message.

**Rules:** SW-12, SW-13, SW-20, SW-23, SW-29, SW-35, SW-40, SW-43; ADR-0002, ADR-0005; UX-9, UX-17.

- [ ] Reducer tests: under show, entering a workspace with three missing members of two apps returns the switch's effects followed by exactly one offer naming the workspace and the two bundle ids once each, in member-id order, and makes no claim. Entering a workspace with no missing member returns the switch's effects alone.
- [ ] Reducer tests: under reopen, entering returns the switch's effects followed by one `launch` per app and no offer, and the state holds one claim per missing member.
- [ ] A reducer table test over the entry paths of Q-F, a switch to the active workspace and koko's own launch included: each path counted plans as above, each other path plans nothing.
- [ ] Reducer tests: `openMissingApps` for the active workspace plans as reopen does; a second one while the claims live returns no effect and adds no claim; one for a workspace that is not active, or that has no missing member left, changes nothing.
- [ ] A reducer test: entering a workspace whose missing app already has a live claim from another workspace adds claims for its members and returns no second `launch`.
- [ ] Reducer tests: `launchFailed` and `launchGaveUp` end every claim of that app with no effect, and the members stay missing; a claim whose workspace is deleted or cancelled is gone; a claim whose member is filled by Issue 02's title match is gone too (Issue 10 rewrites this row: the claim stays).
- [ ] A reducer test for the answer to Q-G.
- [ ] Invariant tests: the checker reports a claim whose member does not exist and one whose member has a window; the invariant holds after every step of the tests above.
- [ ] Codec and state tests: a state with claims encodes without them and decodes with none; a claim change alone is `RuntimeStateChange.none`; a relaunch starts with no claim.
- [ ] `Effect`'s doc comment states D4's rule and the launch sentence above (checked by reading Effect.swift).
- [ ] RandomSequenceTests.swift:143-148 is unchanged; the core generator also sends `openMissingApps`, `launchFailed` and `launchGaveUp`, and the random runs keep passing.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: E17 is option C (decided in mvp-01-hardening #06): the reducer plans the launches and the claims and returns every move; the Engine launches and times (Issues 10 and 11). The "Also needs" line on #06 and E17 is met and dropped.
- 2026-11-19, triage: split in four (D8): 04 the planner, the offer and the claims; 10 a claimed app's window fills its member and is placed; 11 the Engine's launcher, queue and timers; 12 the HUD's Open button.
- 2026-11-19, triage: plan Q2 (D3): a launch claim is transient, kept out of state.json like `drag` (out of `CodingKeys`, reset in relaunch, stripped in `persistedPart`), with a codec test that it is not in the JSON, and an invariant that every claim names a missing member. The `launch` logger is Issue 11's.
- 2026-11-19, triage: plan Q4 (D4): a switch's batch may carry one HUD effect, a new structured case, not a wider `announce(String)`; the platform writes the app names; a click on Open sends an event the reducer re-checks. Effect.swift:3-6 takes the owner's wording. Accepted glitch: an offer may linger about 2 s after the user switches away; a click on it is re-checked, so nothing wrong happens.
- 2026-11-19, triage: self-activation (D5): a claim lives until its window's re-check (`launchFinished`, Issue 10) or the give-up, and learns its app's pid from an observation, so a launch that succeeds sends no event here; only a failure does (`launchFailed`).
- 2026-11-19, triage: delete (D2): deleting a workspace, or cancelling a new one, drops its missing members, and with them their claims.
