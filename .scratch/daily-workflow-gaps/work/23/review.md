VERDICT: CHANGES_REQUESTED

# Issue 23 review

Reviewed `git diff main...HEAD` (commits e7043f6, cc156c2, 731cddd, 23b70f0) in the worktree.

## Acceptance criteria

- [met] Test first: `EventLogLineTests` covers a `switchToNumber` that changes `shown`, one that changes nothing, an `observed` event with and without a display change, and a URL switch's line. Each expected string is written in the test. It fails before the change (the function does not exist). — `Tests/KokoPlatformTests/EventLogLineTests.swift` has all five cases, each with a literal expected string: `a switch that changes shown…` (:12), `a switch that changes nothing still gives shown before and after` (:24), `an observation with a display change says so…` (:47), `an observation with the same displays says so` (:55), `a URL switch gives its number and the display it names` (:75). It also covers hotkey, announce, dropped park, the other switch events and a non-switch event. `EventLogLine` did not exist on `main` before cc156c2, which adds the type and the test together, so the test could not compile before the change. `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` exited 0 (10/10).
- [met] The five log points above write their line, and `swift build --build-tests` shows no new warning. A review reads each call site. — I read each call site. AppDelegate.swift:37-40 logs a sent switch URL as `url switchToNumber N [display <key>]` before `engine.send`; the dropped-URL lines are unchanged. HotkeyService.swift:136-137 logs inside the registration closure, before `send(binding.event)`. Engine.swift:311-316 logs after `state.handle`, with the index, kind and `queuedEventCount`, `shown` before and after, displays same or changed, and the effect count. LiveHUD.swift:35-37 logs the text and `placeInCorner`'s screen. EffectDispatcher.swift:119-128 logs both dropped-park `continue`s with the window key. Each line is `.info` on the shared `events` logger. I touched all six changed sources and rebuilt with `swift build --build-tests`: exit 0, with 0 `warning:` lines. Finding 1 is about what the announce line holds.
- [met] `docs/spec/persistence-and-recovery.md` has the "Event log" passage. — `### Event log` at docs/spec/persistence-and-recovery.md:207-221 gives the level, subsystem and category, the `log stream --level info --predicate …` command, each line's format, a privacy sentence and a link to `parking-and-rescue.md#a-failed-move-is-logged-and-not-retried`. Findings 1, 3 and 5 are about wrong statements and placement inside it.
- [met] No behaviour change: the full suite passes with no test edited. — `git diff main...HEAD --stat` touches no existing test file; it only adds `EventLogLineTests.swift`. The only non-log code change is `LiveHUD.placeInCorner` returning the screen it already picked, with the same side effects. `hasSameDisplays` is a pure read on the `before` copy. The targeted test files of the changed code pass (list below). The full suite is deliver's to run.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0. The targeted test files pass (below). The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments; it can open Issue 20's session): with `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces"'` running, the repro of Issue 22 five times with the AW2724HF below and five times in A, each preceded by a display change. For each try, record whether the switch was lost, and for a lost one where its lines stop: no URL line, a URL line with no `process` line, a `process` line with `shown` unchanged, or `shown` changed and then put back by a later event (name it). Also send `koko://switch?number=9` as the first event after a change and record the `announce` line and its screen. Paste the lines of one lost try into Comments. Then decide with the owner: a fix Issue for the cause found, or the bisect of `11c065d..c3f9757` (Issue 22, step 3). — Not done. It needs the installed app on the owner's Mac (Issue 20's session), and the Issue's Comments have no record of it. Only the owner's session can check this, so it does not hold back the verdict on its own.

## Findings

1. **blocker**, docs/spec/persistence-and-recovery.md:219 and Sources/KokoPlatform/Engine/EventLogLine.swift:5-7. Both say every `events` line holds "no window title, app name or frame", and the spec is meant to describe the code. That is false for the `announce` line. `LiveHUD.announce` logs every HUD text with `privacy: .public`. One of those texts is the zone-size report that `observe` returns (`WorkspaceState+Observed.swift:46`, `:149`, `:561-564`): `"<app name> doesn't fit its zone: 812 × 640 pt in 800 × 600"`. That is an app name (the bundle id when the name is unknown) plus window sizes, logged public. The Issue's Notes ask for both "the texts are koko's own, so public" and a passage saying the log "holds no titles or app names". With the current code, both cannot hold. Fix: keep the announce text public, as the Issue's log point says, so `"No workspace 9"` stays readable in `log stream`. Then correct the spec sentence and the `EventLogLine` doc comment to name the exception: the zone-size report names an app and gives its window's size. Logging the text `.private` instead would show `<private>` in `log stream` and defeat the `koko://switch?number=9` check. If you pick that option anyway, ask the owner first.
2. **minor**, Sources/KokoPlatform/Engine/EventLogLine.swift:99-103. `isSwitch` uses `default: false` on `Event`, which has associated values. SW-40 (docs/swift.md:110) forbids this, so that a new case breaks the build. If a new switch event is added, it would silently lose its `shown` before/after, which is the line this Issue exists for. Fix: list every case and return `false` for the others. Or fold `isSwitch` into the exhaustive `kind` switch, for example a `(kind, isSwitch)` pair.
3. **minor**, docs/spec/persistence-and-recovery.md:215 and Sources/KokoPlatform/Engine/EventLogLine.swift:30-31. The spec reads `queued` as "the events still queued behind it". But `run()` (Engine.swift:250-254) only decrements `queuedEventCount` after `process` returns, so the count includes the event being handled. An event alone in the queue logs `queued 1`, and the spec example `#12 switchToNumber 3 queued 1` reads as one event waiting when none is. Fix: in the spec, say the count includes the event itself ("events sent and not yet done, this one included"), or rewrite the example. Keep logging `queuedEventCount` as the Issue asks.
4. **nit**, docs/spec/persistence-and-recovery.md:209. The tag is `core` · `tested`. README:17 defines `core` as "the everyday path a user takes", and a diagnostic log is not that. The sibling behavior "A failed move is logged and not retried" is `corner case` · `tested`. Fix: use `corner case` (or `safety`) to match the sibling.
5. **nit**, docs/spec/persistence-and-recovery.md:207 and :223. The new section sits between "A cancelled timer never fires" and the closing line "The bar's `snapshot.json` is written right after each successful state write…". That line now reads as part of "Event log". Fix: put the section after that line, just before `## Not covered`.
6. **nit**, Sources/KokoPlatform/HUD/LiveHUD.swift:36. The zone-size report joins its lines with `"\n"`, so its `announce` line spans several log lines in `log stream`. Fix: optional. Swap `\n` for ` / ` inside `EventLogLine.announced`, with a test.

## Checks run by this review

- Setup: `swift package resolve`: exit 0.
- Typecheck: `swift build --build-tests`: exit 0, with 0 `warning:` lines after touching every changed source. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, each run on its own, exit status read directly, all exit 0:
  - EventLogLineTests: 10 passed
  - EngineTests: 8
  - EngineDispatchTests: 24
  - EngineEffectsTests: 6
  - EngineHotkeyTests: 22
  - EngineEveryDisplayTests: 15
  - EngineObservingTests: 10
  - EngineTrustTests: 6
  - HotkeyTests: 10
  - PanelPlacementTests: 9
  - SwitchURLTests: 2
- The test verdict rests on those files: the new test file, the test files of Engine, EffectDispatcher, HotkeyService and the HUD path, and SwitchURLTests for the AppDelegate path. No test reads the log calls themselves; there is no logger seam. The full suite was not run; that is deliver's step.
- Scope: every changed file is in the Issue's **Files** list, plus the workflow's own `.scratch/daily-workflow-gaps/work/23/discovery.md`. There is no scope creep. Writing `shown` before and after for a non-switch event that changes it goes beyond the Issue, but serves its last criterion, and discovery.md records it as a default.

## Resolution

Fix round 1. All six findings fixed; none rejected.

1. **blocker** fixed in 04a2f13. The announce text stays public, as the Issue asks. The `EventLogLine` doc comment and the spec's privacy sentence now name the exception: the zone-size report names an app (its bundle id when the name is unknown, `WorkspaceState+Observed.swift:149`) and gives its window's size, with an example line. The owner was not asked about `.private`, since that option was not taken.
2. **minor** fixed in f62a53f. `isSwitch` lists every `Event` case, with no `default` (SW-40), so a new case breaks the build.
3. **minor** fixed in 04a2f13. The spec now says `queued` counts the events sent and not yet done, this one included, so an event alone in the queue gives `queued 1`. The doc comment on `processed` says the same. The code still logs `queuedEventCount`.
4. **nit** fixed in 04a2f13. The tag is now `corner case` · `tested`, matching "A failed move is logged and not retried".
5. **nit** fixed in 04a2f13. The section now follows the closing `snapshot.json` line, just before `## Not covered`. The Evidence range for `EventLogLine.swift` is updated to `:10-120`.
6. **nit** fixed in 67ad166. `EventLogLine.announced` joins a multi-line text with ` / `. Test first: `EventLogLineTests.a multi-line announcement stays on one log line` failed before the change and passes after it. The spec's announce bullet says so.

Checks after the fixes: `swift build --build-tests` exit 0 with 0 `warning:` lines; `scripts/lint.sh` exit 0; `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` exit 0, 11 passed. No other test refers to `EventLogLine`.
