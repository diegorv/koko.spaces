# Review of 03: An ignored or deferred observation names the reason the core's own gate decided

Ticket: `.scratch/log-architecture-2026-12-03/issues/03-an-observation-names-why-the-core-ignored-or-deferred-it.md`
Discovery and notes: `work/03/discovery.md`, `work/03/notes.md`. Checked against main at 80cca3ff by reading the code only. Nothing was built or run.

## Verdict: APPROVE

There are no blockers or majors. Every file:line reference in the ticket, discovery and notes matches HEAD. The central claims hold:

- Every `Transitions` condition equals the core's guard today.
- The no-main-display formula equals `mainDisplay` after adoption.
- Adding `gate.ignored == nil` to the rescue guard changes nothing.
- Every branch point can read a gate computed from the state before the observation.

Five minor findings and three nits remain. Each one is a guess the build agent would otherwise make, so they are worth applying before hand-off.

### What was verified (no finding)

- `Transitions.lines` is at `EventChangeLines.swift:488-522`, with the conditions at `:492-504` and the doc quote at `:485-486`. The launch suffix is at `:117-120`.
- Engine references: `Engine.swift:187`, `:462` (`let before = state`, taken after the landed parks), `:566`, `:647` (`state.isLaunched`) and `:648`.
- Core references: `Observed.swift:58`, `:134-145`, `:204`, `:284-293`, `:332-375`, `:644-691`, `:776` and `:800`; `Handle.swift:71-77`; `ProfileChoice.swift:12`; `DisplayChange.swift:50-52`; `Relaunch.swift:219`.
- Tests and fixtures: `EventChangeLinesTests.swift:747-816` and `:786-790` (before has a main display, after has none, so the real core would write `deferred: displays unsettled`). `events.ts:150-157`. The spec at `:251` and `:267`. Commits 41c9dbec and 8d6059ad exist, and `Eligibility.isManaged` does switch over `decision`.
- **No main display.** Only two lines write `displays` on the observed path: `Observed.swift:137` and `DisplayChange.swift:56`.
  - Same-configuration path: `hasSameDisplays` requires the observed main id to equal the state's, so both are nil or neither.
  - Otherwise: `adoptDisplays` returns before any change when the observation has no main display.
  - Either way, `mainDisplay` after adoption is nil exactly when `(observation main ?? state main)` is nil. Nothing after `decide` returns nil changes `displays`, so `after.mainDisplay == nil` in `Transitions` is the same value too.
- **Rescue guard.** `rescue` returns `[]` on its first line (`Relaunch.swift:219`) with no main display or no displays, before mutating anything. So `gate.ignored == nil` adds nothing.
- **Order of steps.** Between `Handle.swift:71` and `decide`, only `chooseProfile` runs, and it writes only `activeProfile`. Neither `adoptDisplays` nor `assignWorkspacesToDisplays` writes `isDeskReassertPending`; the only writers are `Observed.swift:368` and `Relaunch.swift:128`. So `isSettled` at `:145` equals `:71`, and a before-state gate is exact at all seven branch points.
- **Skipped `handle`.** `Engine.isReadBeforeKokoParked` only skips `.activated` events, so the Engine's before-state gate always describes an observation that `handle` really ran.
- **Format.** The title is `# 03: …`. `**Status:** ready-for-agent` and `**Blocked by:** none` are in column 0 at the top. `## Comments` is last. The missing `E2E:` line is justified (no desk effect).
- **Size.** The ticket fits one fresh context.

## Findings

### 1. minor: the discovery does not say where `observeFilling` gets the gate, and it misses its second caller

**Location:** discovery, "Files that change", third bullet ("In the same file, the rule reads the gate…"). Ticket AC "One gate, read by the rules".

**Evidence:**
- `observeFilling` is also called by `relaunch`: `WorkspaceState+Relaunch.swift:122`, `let fills = observeFilling(observation, allowsCrossings: false, seatsNewcomers: false).fills`. The ticket and discovery never mention it.
- The discovery has `handle` compute `let gate = …` and says "`Decision` carries the gate". The natural reading is to thread the gate from `handle` into `observe` and `observeFilling`. That edits `Relaunch.swift:122`, which breaks the AC's "no other core line moves".
- Asking the query anywhere after `decide` has adopted the displays changes behavior: in `apply`, or in `handle` after `observe`. On the observation that changed the displays, `hasSameDisplays` is true by then. In `handle` after `observe`, `:368` has also rewritten `isDeskReassertPending`. So `isSettled` reads true, `:369` skips the desk re-assert and `rescue` runs.

**Fix:** replace that discovery bullet with:

> - In the same file, the rule reads the gate. `observeFilling` asks `observationGate(for:)` itself as its first step, before `decide` adopts the displays, because `relaunch` calls it too (`WorkspaceState+Relaunch.swift:122`) and that call stays unchanged. It returns at `:58` on `locked` and `no displays` (`isLaunched` stays in that guard) and passes the gate to `decide`. `decide` `:142` becomes `guard gate.ignored == nil, let main = mainDisplay`, still after adoption. `:134` keeps its own `hasSameDisplays` call, which picks the adoption branch. `:145` takes `isSettled` from the gate. `Decision` carries the gate in place of `isSettled`, and `apply` `:368` and `:375` read `isSettled` and `waitsForButtonUp` from it. `handle` asks the query once more at `:71`, before `chooseProfile`; that query is the same value, because `chooseProfile` writes only `activeProfile`. Never ask the query after `decide` has run (in `apply`, or after `observe` in `handle`). By then the displays are adopted and `:368` has rewritten `isDeskReassertPending`, so `isSettled` would read true on the observation that changed the displays: the re-assert would be skipped and a stray rescued.

### 2. minor: the order of the two unsettled reasons is not pinned

**Location:** ticket AC "The gate, tests first" (last clause). Discovery "Files that change", first bullet. Discovery Plan step 1.

**Evidence:**
- `Unsettled?` is one value, so the gate itself picks between `displays unsettled` and `reassert pending` when both hold. Today `Transitions` puts `!before.hasSameDisplays(as:)` first (`EventChangeLines.swift:502-504`).
- Both can hold. A display change with the button down sets `isDeskReassertPending` (`Observed.swift:368`). If the next observation, with the button up, shows another change, both conditions are true.
- No test pins the order. The three cases in `EventChangeLinesTests.swift:803-816` each have only one condition, and no core test sees the line. An agent who orders the enum the other way changes a line text, which the ticket forbids, and nothing fails.

**Fix:**
- In the ticket AC, replace "displays changed, re-assert pending, settled; and the button." with "displays changed, re-assert pending, both at once (`displays unsettled` wins, as `Transitions` orders them today), settled; and the button."
- In the discovery's first bullet, replace "`unsettled: Unsettled?` (`displays unsettled`, `reassert pending`)" with "`unsettled: Unsettled?` (`displays unsettled`, then `reassert pending` when both hold)".

### 3. minor: `isSettled` could be stored beside `unsettled`, so the rule and the line could read two values

**Location:** discovery, "Files that change", first bullet ("…`waitsForButtonUp: Bool` and `isSettled`").

**Evidence:**
- After this change, the core reads `isSettled` (`Observed.swift:145`, `:368`, `Handle.swift:74`) and the line reads `unsettled`. If `isSettled` is a stored field, a gate can hold `isSettled == true` with `unsettled != nil`, and the decision is to make both read one value.
- Separately, the `Transitions` tests in `KokoPlatformTests` must build gates. The implicit memberwise init of a `package struct` is internal, so they cannot use it.

**Fix:** replace the bullet with:

> - New `Sources/KokoCore/Workspace/ObservationGate.swift`: `ObservationGate` with `ignored: Ignored?` (`locked`, `no displays`, `no main display`, in that order), `unsettled: Unsettled?` (`displays unsettled`, then `reassert pending`), `waitsForButtonUp: Bool`, and a `package init` of those three for the `Transitions` tests. `isSettled` is computed as `unsettled == nil`, not stored. The raw values are the log words, as in `Eligibility.UnmanagedReason`.

### 4. minor: the "One gate" acceptance criterion names no lines, and one reading would change behavior

**Location:** ticket AC "One gate, read by the rules".

**Evidence:**
- The AC says "the observation guards in `WorkspaceState+Observed.swift` … read the query". That file also has the per-window button reads (`:204`, `:666`, `:671`) and the `windowsSeen` and `windowsLeftAtParkPoint` guards (`:776`, `:800`).
- Those two guards test `mainDisplay != nil` on the state only. The gate's no-main rule is `observation main ?? state main`, so switching them changes behavior whenever only the observation has a main display. The ticket lists them as out of scope only in `## Comments`.
- The notes' version of this AC named the lines. The ticket dropped them.
- No test can show that the rules read the gate rather than re-testing the observation. A reviewer has to check it by reading.

**Fix:** replace the AC with:

> - [ ] **One gate, read by the rules:** `observeFilling` (`WorkspaceState+Observed.swift:58`), `decide` (`:142`, `:145`), `apply` (`:368`, `:375`) and the `.observed` case of `handle` (`WorkspaceState+Handle.swift:71`, `:74`) read the query. None of those lines tests `observation.isSessionLocked`, `observation.displays.isEmpty` or `observation.isLeftMouseDown` itself, and `isSettled` is computed only in the gate. These stay as they are: the per-window button reads (`:204`, `:666`, `:671`), `chooseProfile`'s guard (`WorkspaceState+ProfileChoice.swift:12`), `windowsSeen` and `windowsLeftAtParkPoint` (`:776`, `:800`, whose no-main test reads the state only), and `WorkspaceState+Relaunch.swift`. Every existing `KokoCoreTests` test passes with no edit.

### 5. minor: the list of what "deferred" covers leaves out the desk re-assert, so the spec sentence would be incomplete

**Location:** ticket "Problem and evidence", fourth bullet. Discovery "Defaults taken", first bullet. The spec AC depends on both.

**Evidence:**
- `Observed.swift:368-369`: `isDeskReassertPending = !isSettled && observation.isLeftMouseDown` and `let moves = isSettled || isDeskReassertPending ? comeback.moves : reassertDeskOnNewDisplays()`. While the button is down, a display change's re-assert waits, and that observation's line reads `deferred: mouse down` because the button reason wins.
- Neither list names the re-assert.
- The ticket's "still applies" list also leaves out the frontmost focus (`:348-351`, when settled), and its "the display decision" undersells `decide`. The notes have both right.
- The discovery's "unsettled" list leaves out park-point records (`:644`) and size reports (`:670`).

**Fix:**
- Ticket bullet, replace with:

  > - **"Deferred" covers only part of an observation.** While the button is down, the core still applies `decide` (displays, eligibility, restore bursts, the saved arrangement), tab swaps, settled places, gone windows, the frontmost focus when settled, kept crossings and comebacks. It defers the desk re-assert after a display change (it becomes pending), put-backs, fills, joins, rules, seats, the bar rule, re-parks and rescue (`WorkspaceState+Observed.swift:332-375`, `WorkspaceState+Handle.swift:74`). The spec should say so.

- Discovery bullet, replace with:

  > - No line text changes. "Deferred" covers only the work that waits, and the spec sentence names it. While the button is down: the desk re-assert after a display change (pending, `:368-369`), put-backs, fills, joins, rules, seats, the bar rule, re-parks and rescue. While the displays are unsettled: crossings, escapes, park-point records, frame follows, size reports, the frontmost focus, rules, seats away, the bar rule and rescue. With the button up, that same observation runs the desk re-assert and lets newcomers fill and join. The rest of the observation is applied.

### 6. nit: the e2e AC does not run the check that the fixtures depend on

**Location:** ticket AC, last item.

**Evidence:** `e2e/src/fixtures/fixtures.test.ts:18-20` checks that each fixture's Swift test name and literal are still in `EventChangeLinesTests.swift`. "Unchanged" can be true while that check fails, for example if a rewritten test moves a literal into a helper. The notes' AC and discovery step 5 both include `bun test`; the ticket dropped it.

**Fix:**

> - [ ] `e2e/src/fixtures/events.ts` and `e2e/src/oracles/events.test.ts` are unchanged, and `bun test` in `e2e` passes (`fixtures.test.ts` checks that each named Swift test still holds its literal).

### 7. nit: "gives no effect with no main display" is true only without a display profile

**Location:** ticket AC "The core follows the gate". Discovery Plan step 1.

**Evidence:** for an unlocked observation that has displays, `chooseProfile(for:)` runs before `observe` (`Handle.swift:72`) and can return a profile line, which becomes an `.announce` effect. The notes say so ("ignored: no main display can still choose a profile").

**Fix:** "gives no effect with no main display (in a state with no display profile; with one, the profile line can still come, `Handle.swift:72`)".

### 8. nit: the no-main equivalence argument in the discovery covers only one path

**Location:** discovery, "Files that change", second bullet.

**Evidence:** the bullet justifies the equivalence only by `adoptDisplays` refusing an observation with no main display. The same-configuration path (`Observed.swift:137`) replaces `displays` without `adoptDisplays`. It is equivalent only because `hasSameDisplays` (`:289`) requires equal main ids.

**Fix:** after "…because `adoptDisplays` refuses displays with no main (`WorkspaceState+DisplayChange.swift:50-52`)", add: "On the same-configuration path (`:137`), `hasSameDisplays` already requires the observed main id to equal the state's (`:289`), so both are nil or neither."

## Not checked

- Nothing was compiled or run. I did not run `swift test` or `bun test`.
- I did not confirm that the existing core suite catches the late-query trap in finding 1. `RescueTests.swift:138` and the display-change tests look like they would.
- Issues 11 and 18 land first (README D3). They will shift the line numbers in `Engine.swift` and in the spec bullet. The ticket already says its line numbers are at 80cca3ff.
