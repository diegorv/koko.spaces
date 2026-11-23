# 23: koko logs what happens to a switch

**What to build:** Diagnosis only, no behaviour change. Issue 22 merged a fix for two sequences in which a switch is lost around a display change. An independent review (2026-11-23, Issue 22's Comments) found that neither sequence matches what the owner's Mac showed. On the Mac, `desk.shown` kept the old number and nothing moved. Above all, a `koko://switch?number=9` sent as the first event after a display change showed no "No workspace 9", though the core returns that announcement at once and nothing can take it back (`WorkspaceState+Send.swift:6-7`, `EffectDispatcher.swift:155-156`). So either the event never reached the Engine, or the HUD was not visible. Today koko logs nothing on that path, so the Mac cannot tell the two apart.

With this Issue, koko writes one log line at each step a switch passes through: the URL or hotkey arrives, the Engine handles the event (with `desk.shown` before and after), the HUD shows a text, and the dispatcher drops a park. One repro run on the Mac then shows where a lost switch stops.

**Files:** Sources/KokoSpaces/AppDelegate.swift, Sources/KokoPlatform/Hotkeys/HotkeyService.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Sources/KokoPlatform/HUD/LiveHUD.swift, Sources/KokoPlatform/Engine/EventLogLine.swift, Tests/KokoPlatformTests/EventLogLineTests.swift, docs/spec/persistence-and-recovery.md

**Blocked by:** none

**Status:** resolved

**Notes:**

- koko already logs through `Logger(subsystem: "dev.diegorv.koko-spaces", category: …)`: `url` in `AppDelegate.swift:14`, `observing` in `Engine.swift:157`, `effects` in `EffectDispatcher.swift:25`. On 2026-11-23, `log show --last 4m --info --debug --predicate 'subsystem == "dev.diegorv.koko-spaces"'` printed nothing during the repro, because those loggers only write errors and dropped URLs.
- Log points, each a `.info` line in category `events` unless said:
  - `AppDelegate.application(_:open:)`: a switch URL that is sent, with its number and display key (both public: a number and a display UUID, not the URL). The dropped-URL lines stay as they are.
  - `HotkeyService` (`:135`, where a binding's event is sent): the event's kind (for example `switchToNumber 3`).
  - `Engine.process`: every event, with a running index, its kind, and the Engine's `queuedEventCount`. For a switch event (`switchToNumber`, `switchTo`, `switchToPrevious`), also `desk.shown` before and after and the number of effects. For an `observed` event, whether the displays changed from the state's (`hasSameDisplays`) and the number of effects. No titles, no app names, no frames.
  - `LiveHUD.announce`: the text, and the screen it is placed on (`placeInCorner` picks the screen under the pointer, `LiveHUD.swift:68-74`). The texts are koko's own, so public.
  - `EffectDispatcher.dispatchReparks`: a park it drops because the window already has a move pending or landed (`EffectDispatcher.swift:119-120`), with the window key.
- Keep the text in one pure function, `EventLogLine` (for example `static func describe(_ event: Event, shownBefore: [DisplayID: WorkspaceID], shownAfter: …, effects: Int) -> String`), so it can be tested without a logger. The logger calls are one line each.
- Volume: observations come at every scan. Keep their line short. `.info` is not persisted by default and shows only with `log show --info` or `log stream --level info`. That is what the repro uses.
- The spec gains a short "Event log" passage in `docs/spec/persistence-and-recovery.md` (the `effects` log lines are named in `docs/spec/parking-and-rescue.md:93`; link to it). It says what is logged, at which level, how to read it (`log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'`), and that it holds no titles or app names.
- Do not change any behaviour, effect or state. Every existing test passes unchanged.

- [x] Test first: `EventLogLineTests` covers a `switchToNumber` that changes `shown`, one that changes nothing, an `observed` event with and without a display change, and a URL switch's line. Each expected string is written in the test. It fails before the change (the function does not exist).
- [x] The five log points above write their line, and `swift build --build-tests` shows no new warning. A review reads each call site.
- [x] `docs/spec/persistence-and-recovery.md` has the "Event log" passage.
- [x] No behaviour change: the full suite passes with no test edited.
- [x] The typecheck check and the full suite pass.
- [x] Manual check after install (agent on the owner's Mac, recorded in Comments; it can open Issue 20's session): with `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces"'` running, the repro of Issue 22 five times with the AW2724HF below and five times in A, each preceded by a display change. For each try, record whether the switch was lost, and for a lost one where its lines stop: no URL line, a URL line with no `process` line, a `process` line with `shown` unchanged, or `shown` changed and then put back by a later event (name it). Also send `koko://switch?number=9` as the first event after a change and record the `announce` line and its screen. Paste the lines of one lost try into Comments. Then decide with the owner: a fix Issue for the cause found, or the bisect of `11c065d..c3f9757` (Issue 22, step 3).

## Comments

- 2026-11-23: opened after the independent review of Issue 22's fix (see Issue 22's Comments).
- 2026-11-23 (deliver, branch issue/23-koko-logs-what-happens-to-a-switch): added `EventLogLine` and the events-category log lines for each step of a switch, plus the "Event log" spec passage; the fix round kept multi-line HUD text on one line and listed every event case in `isSwitch`. Full suite: 921 tests in 74 suites passed. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED. The manual check after install is still open.
- 2026-11-23, after merge (3d31c55): an automated security review flagged the HUD line, which wrote the HUD text public. A text can name an app (Issue 17's report) or a workspace, against this Issue's own "no app names" rule (its note "the texts are koko's own, so public" was wrong). The HUD line now writes `announce on <screen>` public and the text private (`EventLogLine.announced(on:)` and `oneLine`). The repro still sees a lost switch: after `koko://switch?number=9`, a working Engine writes its `switchToNumber 9` line and an `announce` line. Tests: EventLogLineTests 11 of 11, full suite passed (320 and 921 tests).
- 2026-11-23, Mac session (agent on the owner's Mac, main at 288abe5 installed with scripts/install.sh, arrangement A; settings.json and state.json backed up at 16:07; "Click wallpaper to reveal desktop" set to "Only in Stage Manager" by the owner for displays, race and prompts):
  - The installed build writes the `events` lines: a URL switch gives `url switchToNumber 3 display <id>#0`, then `#8 switchToNumber 3 display <id>#0 queued 1 shown [...] -> [...] effects 0`.
  - The repro of Issue 22, 5 times with the AW2724HF below and 5 in A, each after a display change: no switch was lost (10 of 10), so there is no lost try to paste. In each try the `url` line, the `#n switchToNumber 4` line with `shown` changed and the park effects came in order. Twice an `observed` event right after the switch logged `dropped park of window …: move pending` for the 4 windows the switch was parking (harmless: the switch's own parks were pending). `koko://switch?number=9` first after a change: `announce on AW2724HF: <private>` and the HUD showed "No workspace 9". About 20 other `announce` lines came from Issue 17's report on returns to workspace 2 (GitHub Desktop in a zone narrower than 960 pt). Decision left to the owner: nothing to fix while the loss does not come back.
