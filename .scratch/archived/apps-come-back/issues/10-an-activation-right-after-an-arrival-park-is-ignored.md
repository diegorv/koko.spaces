# 10: An activation right after koko parks a new window does not bring the desk to it

**What to build:** The activation guard (spec "Activation guard", "Where a filled window goes" step 5). An activation of a window that koko parked on its arrival less than 10 s ago is ignored, whatever scan asked for it, so the desk does not switch to that window's workspace. Today only the activation read by the scan that parked the window is dropped (`isReadBeforeKokoParked`, `Engine.swift:565-577`). An activation that arrives in a later notice still takes branch 4 of the `activated` rule and switches the target display to the hidden workspace (`WorkspaceState+Activated.swift:52-58`). The 2026-12-01 probe (Comments) saw this after a Chrome ⌘Q: the window Chrome restored was parked in workspace 1 by its quiet rule, and its activation switched the AW2724HF to workspace 1 unasked. This changes the quiet rule's behaviour too, not only the fill's: a quiet rule's newcomer parked in a hidden workspace is guarded the same way.

- **Which parks are guarded.** An arrival park is a park koko makes of a window on its arrival, which the Engine already tells apart for the scan guard (`Engine.swift:437-446`):
  - on an `.observed` event, a `.park` effect for a window the state did not hold before the event (the branch at `:440-444`): a quiet rule's newcomer, and a fill while running (04);
  - on an `.observed` event, a `.park` effect for a window whose member id changed in that event: the extended give-back's move into a returned place (06);
  - on `.launched(persisted:…)`, a `.park` effect for a window the persisted state did not hold: a launch fill (03). A re-matched window parked with its hidden workspace keeps its window key and is not guarded.

  A switch's, a send's, a variant change's or a display change's parks are not guarded: ⌘-Tab back to an app right after its workspace was hidden still brings the desk to it, as today.
- **The record.** Beside `parkedByEvent` (`Engine.swift:171`), the Engine keeps each arrival park's time, `scheduler.now` when the event was processed, by window key. It is pruned as `parkedByEvent` is (`:434-436`, an entry goes once the state no longer holds the window as parked) and once it is older than the guard. It is Engine state, not core state, and is never written.
- **The guard.** Where `process` drops a scan's activation today (`:418-419`), an `.activated(pid:focusedWindow:)` is also dropped when its window is tracked, the state holds it as parked, and its arrival park is less than `activationGuardSeconds` old by `scheduler.now`, whatever `scanAskedAt` is. Dropped means what today's guard does: `state.handle` is not called, so nothing switches, nothing is focused and the focus bookkeeping stays. Rename `isReadBeforeKokoParked` if it now covers both rules, and update its doc comment; its other caller is `acceptForeground` (`Engine+Observing.swift:36`). It lives in the Engine because an `.activated` event carries no time and the scan guard it extends is there.
- **The setting.** The 10 s is the `settings.json` key `activationGuardSeconds` (default 10), with no Settings window row, following 01's keys: a `Double` field on `UserSettings` (`Sources/KokoCore/Settings/UserSettings.swift`), decoded in `UserSettings+Codable.swift` as `accordionPadding` is (a value that does not decode, or that is negative, not finite or above 01's cap of 86 400 s, is the default) and always encoded. Its default sits with the other defaults in `Sources/KokoCore/Settings/WaitingPlaceSettings.swift` and uses the same validity check, but it is not a field of `WaitingPlaceSettings`: the core never reads it. The Engine reads `settings.activationGuardSeconds` (`Engine.swift:59`). A value of 0 turns the guard off and leaves today's scan guard.

**Docs:**
- `docs/spec/windows-come-and-go.md`: "A ruled app's new window opens in its workspace", the quiet rule's "Its workspace is hidden" bullet (W:24), says that an activation of the parked window from a later scan within 10 s is ignored too, names the Engine test, and drops the part of its known limit this fixes. The section 04 wrote on a fill while running says the same for a filled window. The Fixed values table gains a 10 s row that names `activationGuardSeconds`.
- `docs/spec/switching-and-show-all.md`: "⌘-Tab to an app whose windows are all elsewhere: the desk follows" (:145-151) gains the exception: an activation of a window koko parked on its arrival less than 10 s ago switches nothing.
- `docs/spec/persistence-and-recovery.md`: the settings.json paragraph (P:135) lists `activationGuardSeconds`, its default and the fallback.
- `docs/manual-checks.md`: the ⌘Q check 04 added gains the step under Manual checks below, with this Issue under its **Points here** and a Record line.

**Files:** Sources/KokoPlatform/Engine/Engine.swift,Sources/KokoPlatform/Engine/Engine+Observing.swift,Sources/KokoCore/Settings/UserSettings.swift,Sources/KokoCore/Settings/UserSettings+Codable.swift,Sources/KokoCore/Settings/WaitingPlaceSettings.swift,Tests/KokoPlatformTests/EngineActivationGuardTests.swift,Tests/KokoPlatformTests/EngineObservingTests.swift,Tests/KokoPlatformTests/EngineFillTests.swift,Tests/KokoCoreTests/SettingsCodecTests.swift,docs/spec/windows-come-and-go.md,docs/spec/switching-and-show-all.md,docs/spec/persistence-and-recovery.md,docs/manual-checks.md

**Blocked by:** 06

**Status:** wontfix

**Notes:**

- **Why needs-info** (owner, 2026-12-01). In the Chrome probe (Comments) the unasked switch came about 21 s after the picker was parked, so the 10 s guard written here would not have caught it, and what activated Chrome then is unknown. Before this Issue runs, the main session repeats the probe while logging Chrome's activations (the Engine's activation notices, or `NSWorkspace.didActivateApplicationNotification`) beside the CG and `koko state` polls, and records what triggered the switch in Comments. The owner then confirms the guard's rule (a fixed time, the burst, or something else) and this Issue is rewritten to match before it is set to `ready-for-agent`.

- Read 03's, 04's and 06's code first: the launch fill's parks, the running fill's parks in `observe`'s effects, and 06's move, which changes a window's member id without a new window key.
- Template: `EngineObservingTests.swift` "a ruled window parked by the scan is not switched to by the scan's activation of its app" (`:439`), and `EngineFillTests` (04). `Tests/KokoPlatformTests/Support/FakeScheduler.swift` gives the clock; advance it between the park and the activation.
- The scan guard stays as it is: the activation read by the parking scan is dropped whatever its age.
- Cost the owner accepted: ⌘-Tab or a Dock click to an app within 10 s of koko parking its new window shows nothing. After that it switches as today. A window parked in a hidden workspace (a profile picker that filled a hidden place included) is reached that way, so it can take up to 10 s.
- Shared docs: `docs/spec/windows-come-and-go.md` is in 04's, 05's and 06's Files, and `docs/manual-checks.md` in 04's, 07's and 08's. 10 runs after 04, 06 and 08, and before 05 and 07, which are blocked by it, so they never run beside it.
- E2E: no scenario activates a ruled app right after its window parks (day-02 matches "opened in" only in link checks). If one is found, add an `E2E:` line naming it.

- [ ] Test first (SettingsCodecTests): an `activationGuardSeconds` that is missing, negative, not finite, not a number or 86 401 reads as 10. A valid value (0, 3 or 86 400) reads as given, and encoding writes the key.
- [ ] Test first (`EngineActivationGuardTests`): a quiet rule (Chrome → hidden workspace 1) parks a new Chrome window. An activation of that window from a later scan, 9 s after the park, switches no display, focuses nothing and leaves the desk as it was. The same activation 11 s after the park switches the target display to workspace 1, as today.
- [ ] Test first: a fill's park while running (04) and a launch fill's park (03) are guarded the same way. At launch, a re-matched window parked with its hidden workspace is not guarded: its activation 1 s after the launch switches as today.
- [ ] Test first: a window the extended give-back (06) moves into a hidden place and parks is guarded from that park.
- [ ] Test first: a switch's parks are not guarded. After a switch hides workspace 2, an activation 1 s later of a window parked by that switch brings workspace 2 back, as today.
- [ ] Test first: with `activationGuardSeconds` 3, an activation 4 s after an arrival park switches. With 0, only today's scan guard drops anything.
- [ ] The scan-guard test at `EngineObservingTests.swift:439` passes unchanged, and every other Engine test passes. Any test that activated a parked newcomer within 10 s and expected a switch moves its activation past the guard or names why it changes; none is weakened.
- [ ] `docs/spec/windows-come-and-go.md` (W:24, the fill section, the Fixed values row), `docs/spec/switching-and-show-all.md` (:145-151), `docs/spec/persistence-and-recovery.md` (P:135) and `docs/manual-checks.md` (the ⌘Q check's new step) are updated.
- [ ] The typecheck check and the full suite pass.

## Manual checks

- `docs/manual-checks.md`, the ⌘Q check 04 adds, after install: with Chrome ruled quietly to workspace 1 and workspace 1 hidden, quit Chrome with ⌘Q and reopen it. No display switches to workspace 1 on its own, and the HUD names where Chrome's window went. If Chrome shows its profile picker, the picker has filled workspace 1's place and is parked: bring Chrome forward with ⌘-Tab once 10 s have passed (koko switches to workspace 1, as asked), pick the profile, and the restored window ends in the place's zone.

## Comments

- 2026-12-01, main session: in the Chrome probe (04's Comments), the profile picker (1024 × 822, window 449699) was parked in workspace 1 by Chrome's quiet rule at +3.6 s, and at +24.3 s the AW2724HF switched to workspace 1 unasked, showing that same picker (`WorkspaceState+Activated.swift:52-58`). The window Chrome restored (449716) appeared only after the owner picked the profile. The activation came about 21 s after the park, so a 10 s guard would not have caught it.
- 2026-12-01, owner: the guard covers only parks on a window's arrival (a fill, a quiet rule's newcomer, 06's move); parks from a switch or a send stay unguarded, so ⌘-Tab back to an app still follows it. A Dock click on Chrome in the first 10 s after its picker filled a hidden place doing nothing is accepted; `activationGuardSeconds` can shorten it.
- 2026-12-01, main session: the probe the Notes ask for, with koko running and Chrome ruled quietly to workspace 1 (hidden). It recorded `NSWorkspace` activations, launches and quits, koko's debug log and `koko state` every 200 ms (`tmp/chrome-probe-2026-12-01/` in the owner's checkout, not tracked).
  - Chrome quit at 20:35:18Z and reopened. It activated at 20:35:24.4Z, before it had any window, so koko had nothing to switch to (`activated … effects 0`).
  - Its profile picker filled Chrome's place at 20:35:25.0Z, parked in workspace 1.
  - Herdr was active again at 20:35:29Z. In the next 39 s there was no Chrome activation and no switch.
  - The owner then switched to workspace 1 from the bar and picked the profile. Chrome's restored window appeared about 2 s before the picker closed, and the extended give-back moved it into zone 1.
  - What caused the jump in the morning's probe (+24.3 s) is still unknown.
- 2026-12-01, owner: closed `wontfix`. 05, 07 and 09 no longer wait on it. If an unasked switch is seen again, a new Issue starts from a recording of it.
