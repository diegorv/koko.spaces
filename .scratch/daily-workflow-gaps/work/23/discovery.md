# Issue 23 discovery

## Files that change

- `Sources/KokoPlatform/Engine/EventLogLine.swift` (new): `package enum EventLogLine`, pure text, and the shared `events` logger.
- `Sources/KokoSpaces/AppDelegate.swift:36`: before `engine.send`, `.info` "url switchToNumber N [display <key>]".
- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:135`: "hotkey <kind>" before `send(binding.event)`.
- `Sources/KokoPlatform/Engine/Engine.swift:306-307` (`process`): after `state.handle`, one line with index, kind, `queuedEventCount`, `shown` before/after (switch events), displays same/changed (observed), effect count.
- `Sources/KokoPlatform/HUD/LiveHUD.swift:27-34`, `:68-74`: `placeInCorner` returns the screen it used; `announce` logs the text and that screen's `localizedName` ("no screen" when none).
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:119-120`: the two `continue`s log "dropped park of window K: move pending" / ": landed after the observation".
- `Tests/KokoPlatformTests/EventLogLineTests.swift` (new), `docs/spec/persistence-and-recovery.md` ("Event log" passage, links `parking-and-rescue.md`).

## Plan

1. Test first: `EventLogLineTests` with the five cases the Issue lists (switch that changes `shown`, one that changes nothing, observed with/without display change, URL line), plus announce and dropped park. Expected strings written out. Fails to compile before the type exists.
2. `EventLogLine`: `kind(_ event:)` (exhaustive switch, SW-40; numbers and display keys only, never names, titles, templates or points), `url(number:display:)`, `processed(_:index:queued:shownBefore:shownAfter:displaysChanged:effects:)`, `announced(_:on:)`, `droppedPark(_:reason:)`. `shown` printed sorted by display key: `[<uuid>#0:1 <uuid>#1:2]`.
3. Wire the five call sites, one `Logger(...category: "events").info("\(line, privacy: .public)")` each.
4. Spec passage.

## Prior art

`ProbeTextTests` / `ProbeText` (pure text enum, `package`, tested by exact strings); `EffectFailureSummaryTests`.

## Risks

- No behaviour change is intended; the only non-log edit is `placeInCorner` returning its screen. The full suite (deliver) checks it.
- Volume: one line per event; observed lines are short (no windows).
- The log calls themselves are not tested (no logger seam); a review reads each call site, as the Issue says.

## Defaults taken

- `shown` before/after is also written for a non-switch event whose `shown` changed (an `activated`, a `delete`...), so the manual check can name an event that puts a switch back (criterion 6). Switch events always carry it.
- The display key (`uuid#index`) is logged, the form `koko://switch` carries.
- The screen is named by `NSScreen.localizedName` (for example "AW2724HF"), public: a display model name.
- The manual check after install is left for the owner's Mac (Issue 20's session); this run does not do it.
