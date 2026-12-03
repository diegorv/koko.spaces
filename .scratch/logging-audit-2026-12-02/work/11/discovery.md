# 11 discovery: a switch says what it did, a send or zone hotkey that did nothing says why

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 80cca3ff. Repeats `work/25` (pure line tests on built states, an Engine wiring test through a temp-folder `EventLogFile` in `EngineDispatchTests`, literal e2e fixtures from the Swift tests); only what differs is listed.

## Files that change

- New `Sources/KokoCore/Workspace/WorkspaceState+SwitchCheck.swift`: `package enum SwitchRefusal` (`not launched`, `no workspace`, `display gone`, `no target display`, `no previous`, `display shows nothing`), `package struct SwitchTarget` (workspace, display switched), `package func switchTarget(of: Event) -> Result<SwitchTarget, SwitchRefusal>?` (nil for other events), and the guards the rules call: `switchRoute(of:)` (the handler's four cases, `WorkspaceState+Handle.swift:95-106`), `deskSwitchCheck(to:on:)` (`switchDesk`'s guard, `WorkspaceState+Switch.swift:115-116`, and `switchTo`'s, `:37`), `ownDisplayCheck(of:)` (`switchToOwnDisplay`, `:52-63`), `previousCheck(on:)` (`:170`).
- `WorkspaceState+Handle.swift:95-106`: the four switch cases go through `switchRoute(of:)`; `displayActedOn(naming:)` (`:270`) returns a `Result` so `display gone` and `no target display` are told apart.
- `WorkspaceState+Send.swift`: `switchTo(number:on:)` and `switchToOwnDisplay(number:)` (`:5-21`) fold into `switchRoute`; `frontWindow(on:)` (`:189-198`) becomes `try? frontWindowCheck(on:).get()`; `sendable(_:)` (`:103`) likewise over `sendableCheck(_:)`; `sendFrontWindow` and its show-all branch (`:36-83`) decide through one `sendStep(toNumber:)`.
- `WorkspaceState+Zone.swift:13-22`: `putFrontWindowInZone` decides through `zoneStep(_:)`.
- New `FrontWindowRefusal` and `package func frontWindowRefusal(of: Event) -> FrontWindowRefusal?` (send and zone events only), reasons: `not launched`, `no main display`, `no target display`, `showing all`, the six `frontWindow` nils (`display shows nothing`, `no focused member`, `focused member gone`, `window not tracked`, `window left alone`, `window parked`), the show-all send's `window has no workspace`, and `same workspace`.
- New `Sources/KokoPlatform/Engine/ActionLines.swift` (pure): `switchLine(_:before:after:index:)`, `frontWindowLine(_:before:hadEffects:index:)`; outcome from `before`/`after` only: `switched` when `shown[display]` changed (` via preferred|other` for `switchToNumber` with no display and `switchToOwnDisplay`, by `before.preferredDisplays[number]`), `re-assert` when it showed the workspace, else `focus only` on the display that shows it.
- `Engine.swift:629` (`logChanges`): the switch line, then the `did nothing` line when the event had no effects, before `EventChangeLines`.
- Tests: new `Tests/KokoCoreTests/SwitchCheckTests.swift`, `FrontWindowCheckTests.swift`; new `Tests/KokoPlatformTests/ActionLinesTests.swift`; three cases in `EngineDispatchTests.swift`; `e2e/src/fixtures/events.ts` + `e2e/src/oracles/events.test.ts`.
- `docs/spec/persistence-and-recovery.md:255`: one bullet for the lines, evidence entry.

## Defaults taken

- `previous is the shown workspace`: no guard gives it (`switchToPrevious` refuses only with no previous, `:170`), so it reads as the `re-assert` (or `focus only`) outcome, as the Issue's last comment expects.
- Extra reasons from guards the Issue does not list: `not launched` (`handle`'s guard), `no workspace`, `display gone`, `no main display`, `window has no workspace`.
- `switchToNumber` with no such workspace is `refused: no workspace`; its HUD announcement still goes out, so the front-window rule for "no effects" does not apply to switches.
- "Each switch rule returns no effects exactly when the query gives a reason": asserted as "only announcements"; a re-assert of a desk already in place returns no effects and is no refusal, tested on its own.
- Order: switch line, then `did nothing`, then the change lines.

## Risks

- `focus only` and `via preferred` are tested on built states only, never on two displays live.
- The send/zone restructure touches CLI checks through `frontWindow(on:)`/`sendable`; `CommandResolverTests`, `SendTests`, `PutInZoneTests`, `ShowAllTests` guard them.
