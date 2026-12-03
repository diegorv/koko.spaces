# Ticket review: 11, the Engine's step ends in one of three named endings

**Verdict: ready after fixes.** It is an extraction, not a rename. The risk is low and the value modest. Build it in the simpler shape below. Of the M4 Issues, this is the first to cut.

Read at 4b014d58, whose `Sources/` matches eb97bf0a. I ran `lizard` 1.26.1 on `Engine.swift` and nothing else. Nothing was built or tested.

## Verified by reading

- **Split point.** Everything from `:453` to `didHandle` at `Engine.swift:540` runs for every Event. The quit is the `if` at `:541-549`, and it skips none of that. Its `logArrangementSavedAtQuit` (`:542`) leaves with log-architecture 01.
- **Dropped-dispatcher check.**
  - Quit: at `:544`, before `dispatch` (`:545`), `waitForEffects` (`:546`) and `persist` (`:547`).
  - Observation and every other Event: at `:571` and `:585`, after `await persist` (`:550`).
- **The `defer`s.** They are at `:454-455` and run in reverse: the revision bump, then the count. Both run after the last `await` (the stacking read, `:583`) and on the quit's early return.
- **`foregroundOrder += 1` (`:472`).**
  - It comes after `acceptForeground` (`:469-471`), which accepts a notice only while `notice.order == foregroundOrder` (`Engine+Observing.swift:34`).
  - It comes before the first `await` (`:547` / `:550`); nothing between `:472` and those lines suspends.
  - The second reason is half written already, in the property doc (`Engine.swift:117-118`). `appActivationReceived` bumps the same counter (`Engine+Observing.swift:14`).
- **Today's measure:** `lizard -Ecognitive` gives `process@452-590` CogC 43, CCN 46, NLOC 116.

## Major

- **M1. "Measured with `scripts/health.sh`" cannot be checked.**
  - The script calls `lizard -l swift --csv Sources` (`scripts/health.sh:139`, `:167`). That prints CCN only, for functions over CCN 10, and no cognitive complexity.
  - Fix, AC3: "**Measured:** `lizard -Ecognitive -l swift Sources/KokoPlatform/Engine/Engine.swift` gives the `CogC` of `process` before and after, and of each ending. Use the `process@` row with three parameters; the one-line wrapper at `:446` also matches. Record both numbers under `## Comments` and in the README."
  - The same fix applies to the README's "from `scripts/health.sh`" and to Issue 10's gate of 15.
- **M2. A simpler shape is left out, and the text leaves the shape open.**
  - Issue 10 keeps two saves after `persist` (its discovery: "after `persist`, `writeSettings([.variants])` then the profile"). So Decision 6's "if one call" case will not happen, and the discovery takes a fourth helper, `persistThenSettings` (discovery, Defaults bullet 5).
  - Simpler: `process` hands a quit to its ending and returns. Otherwise it calls `persist` and the saves that follow the write once, then the observation's or the other Event's ending, which both begin after the write.
  - That writes ADR-0005's rule and its exception once, in a few lines of `process`. It needs no fourth name, and the two endings lose `unwritten`.
  - Fix, replace Decision 6 with: "The quit's ending writes inside itself, after its restores. The other two begin after the write: `process` calls `persist` and the saves that follow it once, then one of them. No fourth helper."
  - Fix, in What to build: "an observation (the re-parks and the park-point and window-list work, after the write) and every other Event (dispatch, after the write)".

## Minor

- **m1. The Problem section says the rule is readable "only by following all three".** That is false: the doc of `process` states the rule and the quit's exception (`Engine.swift:396-405`).
  - Fix: "The doc of `process` states the rule (`:396-405`). The code shows it only through an early return in the middle and a final `if` forty lines below."
- **m2. The quit decision says nothing written covers the quit's settings, but the quit's settings are handled.**
  - `updateVariantDefinitions` runs for the quit too (`:525`), so `settings.variants` can change in memory.
  - `Engine.quit()` awaits the last save and runs `retryVariantMirror`, which writes the variants (`Engine.swift:365-375`, `Engine+VariantRecovery.swift:154-162`).
  - Fix: "A quit's step saves no settings. `quit()` then awaits the last save and retries the variant mirror. The doc comment says both."
- **m3. Pinning is undecided.** The AC says tests stay unchanged. The discovery (Plan 1-3) adds tests that fill gaps.
  - Fix: add an AC: "Each ending's order is pinned by Issue 09, by log-architecture 04's tests or by `RandomEngineRun.swift:927-951`, named under `## Comments`. An order none of them pins gets a test, seen failing on a swap and committed as `test:` before the move."
- **m4. The Order line leaves out two pending Issues that add lines to the shared part.** The discovery names them (Risks bullet 4).
  - Fix: "Also re-read for `focus-border-crossing` 04 and `logging-audit-2026-12-02` 30 if they have landed."

## Worth doing?

- **What is left to move.** After log-architecture 04 and Issue 10, the endings hold about:
  - the quit: five lines;
  - the observation: the `isSettled` filter, `dispatchReparks`, two `StepLog` calls and the stacking read;
  - any other Event: three lines.
- **The gain.** Moving them takes out the quit's `if`, the observation's `if`/`else`, the closure that holds an `if case`, and `if readsStacking`. That is about 8-10 of the step's CogC by hand, and the mid-step `return`.
- **The risk is low.** No statement crosses an `await`, the `defer`s stay, and Issue 09, 04's tests and the random run's ADR-0005 check guard the order.
- **The value is modest,** because the doc already states the rule. Keep the gate of 15, and drop this Issue first if time is short.

## Order, scope and what I could not check

- **Order.** "Blocked by: 10" is right: Issue 10 rewrites `:525-565`, the lines the non-quit endings start with.
- **Scope.** About 60 changed lines in one file, one run. **Not checked:** the CogC after log-architecture 04 and Issue 10, because that code does not exist yet, and how `lizard` counts closures in Swift.
