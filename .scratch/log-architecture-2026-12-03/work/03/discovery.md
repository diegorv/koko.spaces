# 03 discovery: why an observation was ignored or deferred comes from the core

No `spec.md`. The decisions come from the ticket and from the log review (`work/evaluation.md`, cost C2, option O4). Lines at 80cca3ff. `EventChangeLines.Transitions` (`EventChangeLines.swift:477-523`) tests the core's guards again on the observation and the two states (`:492-504`). Today each condition equals the core's (`WorkspaceState+Observed.swift:58`, `:142`, `:145`, `:375`; `WorkspaceState+Handle.swift:71`, `:74`), so no line text changes. The pattern is Issue 13's `Eligibility.decision`: a pure query that the rule itself switches over.

## Files that change

- New `Sources/KokoCore/Workspace/ObservationGate.swift`: `ObservationGate` with `ignored: Ignored?` (`locked`, `no displays`, `no main display`), `unsettled: Unsettled?` (`displays unsettled`, `reassert pending`), `waitsForButtonUp: Bool` and `isSettled`. The raw values are the log words, as in `Eligibility.UnmanagedReason`.
- `WorkspaceState+Observed.swift`, beside `hasSameDisplays` (`:284-293`): `package func observationGate(for:) -> ObservationGate`, pure, asked of the state before the observation. No main display means `(observation.displays.first(where: \.isMain) ?? mainDisplay) == nil`. That equals `mainDisplay` after adoption, because `adoptDisplays` refuses displays with no main (`WorkspaceState+DisplayChange.swift:50-52`).
- In the same file, the rule reads the gate. `observeFilling` `:58` returns on `locked` and `no displays`. `decide` `:142` becomes `guard gate.ignored == nil, let main = mainDisplay`, still after adoption, and `:145` takes `isSettled` from the gate. `apply` `:368` and `:375` read `waitsForButtonUp`. `Decision` carries the gate.
- `WorkspaceState+Handle.swift:71-77`: `let gate = observationGate(for: observation)`. The rescue guard becomes `gate.ignored == nil, gate.isSettled, !gate.waitsForButtonUp`. The result is the same, because `rescue` returns nothing with no main display or no displays (`WorkspaceState+Relaunch.swift:219`).
- `EventChangeLines.swift:473-523`: `Transitions.lines(for observation:, gate:, index:)` reads no state. The precedence stays: ignored, then the button, then unsettled. App lines are written only when `gate.ignored == nil`. The doc names `observationGate` as the source of the reasons.
- `Engine.swift:648` passes `before.observationGate(for: observation)`. `before` is the state `handle` started from (`:462`).
- Tests: new `Tests/KokoCoreTests/ObservationGateTests.swift`; `EventChangeLinesTests.swift:747-816` pass gates instead of states; one new test in `EngineDispatchTests.swift`.
- `docs/spec/persistence-and-recovery.md`: the last sentence of `:251` and the evidence at `:267`.
- Unchanged: the line texts, `e2e/src/fixtures/events.ts:150-157` and `e2e/src/oracles/events.test.ts`. The test names and literals stay the same.

## Plan (tests first, each seen failing)

1. Write `ObservationGateTests`. One row per reason, plus the precedence (locked, then no displays, then no main display). No main display only when neither the state nor the observation has one. Displays changed, reassert pending, settled, and the button. Then the core follows the gate: `handle` changes nothing for a locked observation or one with no displays, gives no effect with no main display, and joins no newcomer while the button is down. It fails: there is no `observationGate`.
2. Add the type and the query, and switch the seven branch points. Run `ObservationGateTests` and the whole `KokoCoreTests` with no existing test edited.
3. Rewrite the `Transitions` tests to pass `ObservationGate` values, keeping their names and literals. Add `the reason is the gate's, not the observation's own fields`: an unlocked observation with a locked gate writes `ignored: locked` and no app line. They fail: there is no `gate:` parameter. Then change `Transitions` and `Engine.swift:648`.
4. Add an Engine test through the real core. Button down, button up, locked and unlocked observations write `deferred: mouse down`, `no longer deferred`, `ignored: locked` and `handled again`. It passes before step 3 too: it guards the wiring, and there is no divergence to reproduce.
5. Edit the spec sentence and evidence. Run `swift format lint --strict` and `bun test` in `e2e`.

## Defaults taken (open questions)

- No line text changes. "Deferred" covers only the work that waits, and the spec sentence names it. While the button is down: put-backs, fills, joins, rules, seats, the bar rule, re-parks and rescue. While the displays are unsettled: crossings, escapes, frame follows, the frontmost focus, rules, seats away, the bar rule and rescue. The rest of the observation is applied.
- No main display keeps today's order: `decide` adopts first, then returns, so nothing changes. The simpler alternative, the owner's call, is to return before `decide` for every ignored reason. That only skips the display refresh of a state that already has no main display.
- `isLaunched` stays out of the gate (the Engine checks `state.isLaunched` at `Engine.swift:647`). The per-window button reads (`Observed.swift:204`, `:666`, `:671`) and `chooseProfile`'s own guard (`ProfileChoice.swift:12`) stay as they are.
- Out of scope, noted for later: the Engine's copy of `isSettled` (`Engine.swift:566`), the guards of `windowsSeen` and `windowsLeftAtParkPoint` (`Observed.swift:776`, `:800`), and the launch line's `observation locked` suffix (`EventChangeLines.swift:117-120`).

## Risks

- The edits are in the observation path, which is hot and subtle. Each one gives the same value as before; the proof is the core suite passing with no test edited. A future core branch that skips work without going through the gate still gets no line, as with `Eligibility`.
- Issue 30 (needs-triage) and Issue 11 (todo) touch `Engine.swift`, the spec bullet at `:251` and `events.ts`, so a small rebase conflict is possible. There is no code overlap with Issue 30, which works in `WorkspaceState+Fill.swift`.
- The display-change reasons are tested only on states built by hand, never on two displays live.
