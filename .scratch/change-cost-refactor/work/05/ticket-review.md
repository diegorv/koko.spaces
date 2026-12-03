# Review: 05, the Engine names its two Event policies

Read at 4b014d58. `Sources/` and `Tests/` are unchanged since eb97bf0a, so every line number in the Issue and the discovery still holds. Nothing was built or run.

**Verdict: ready after fixes.** The code facts hold. The order is the wrong way round, and the ACs leave both lists unguarded while the agent retypes 53 cases.

Counts: blocker 0, major 2, minor 3, nit 1.

## Major

**M1. Land 05 before bug-audit-2026-12-01 Issue 10, not after it.** 05 changes only the two `switch` heads (`Engine.swift:530-537`, `:557-561`). Bug 10 rewrites what the renumber does and when it saves ("the settings write lands before the runtime write"). That bug cannot be `resolved` until E2E coverage or an owner sign-off exists (its "Current E2E gap"; `docs/agents/issue-tracker.md:22, :32`), so "moves to ready-for-agent when that Issue is resolved" can hold a 30-line refactor back for weeks. If 05 lands first, the bug agent finds one exhaustive switch whose doc explains the cancel case. That case sits right on the number-ownership question the bug is about. Either rebase is trivial.
Fix, Order line: "Can start now. If `bug-audit-2026-12-01` Issue 10 or `log-architecture-2026-12-03` Issue 04 has merged, re-read both blocks there." Set it to `ready-for-agent` and update README row 05. If the owner still wants to wait, wait for the merge, not for `resolved`.

**M2. No criterion checks the lists themselves.** The only pinning test covers the cancel case. While the agent writes 53 cases by hand, one misplaced case passes every existing test (discovery Risks: "adding an event is caught by none"). The discovery thinks `.launched` would be caught by `EngineProfilesTests.swift:188`. It would not: line 237 checks the writes only before the launch, and the launch's profiles event, built with "casa" when it is queued (`Engine+Launch.swift:47`), writes "casa" back after the stray nil. Also, the discovery's default "internal, not package" makes its own table test impossible: no test uses `@testable` (`grep -r @testable Tests` finds nothing), and SW-26 makes cross-module members `package`.
Fix, add an AC: "**Table test:** `@Test(arguments:)` over one sample of every Event checks both properties against expected values that the test writes as its own exhaustive switches (re-sync true for 3 cases, profile true for 2). It is seen failing on one case flipped in the source. The properties are `package`."

## Minor

**m1. "Not in the list on purpose" is not what the evidence says.** `EngineRequestTests.swift:2881` pins the opposite edge: a renumber *into* a freed number drops the rule left there. Its setup uses `setAppRule`, which only tests call (`Engine+Settings.swift:48-54`; no caller in `Sources/`). bc5e2fc0 added `.delete` and never mentions the cancel. Keeping cancel out is still right. Settings outlive a state reset, so a fresh launch keeps the rules for numbers 2-9 that no workspace holds, and the Settings window lists such rules on their own (`SettingsWindowModel.swift:632`). A Cancel must not erase a rule that sat on the number before ⌃⌥⌘N minted it. The other side, read and not run: `koko rule-set app 3` while the new workspace 3's prompt is open succeeds (`CommandResolver.swift:1058-1067` has no prompt check), and the Cancel then leaves that rule on a number no workspace holds. `docs/spec/windows-come-and-go.md:40` says only a hand edit does that.
Fix, decision bullet 3: "Cancelling a new workspace frees its number and stays out of the list: the number may carry a rule from before ⌃⌥⌘N minted it (a state reset, a hand edit), and a re-sync would erase it. For every other event the list changes nothing, because no number moves. A rule set during the prompt is left on a free number, against `windows-come-and-go.md:40`; that gap is the owner's call, not this Issue's." Raise that gap with the owner.

**m2. The pinning test's setup is open, and it is never seen failing.** One agent will put the rule in place before ⌃⌥⌘N. Another will set it during the prompt, which pins the spec gap as if it were intended. Spec story 31 asks for the test to be seen failing first.
Fix, AC 1: "In `EngineRequestTests`, an Engine launched with settings that rule an app to the number ⌃⌥⌘N will mint, where no workspace holds that number, handles `.newWorkspace` then `.cancelNewWorkspace`. The rule stays in `engine.settings.appRules` and `engine.state.appRules`, and no `.appRules` save happens. It passes at the base, is seen failing with `.cancelNewWorkspace` added to the list, and is committed as `test:` first."

**m3. The a1281ea8 story is mixed up.** a1281ea8 fixed a scan handled *before* the launch by adding `state.isLaunched` (`EngineProfilesTests.swift:184-188`). It did not touch the list. The list must stay explicit for a different reason. `activeProfile` is transient (`WorkspaceState.swift:105-110`, not in `CodingKeys` :216-217), so `.launched` resets it to nil (`WorkspaceState+Handle.swift:292`, `+Relaunch.swift:79`). The launch's `appRulesChanged` (`Engine+Launch.swift:46`) then runs before the profiles event. Put either one in the list and nil is written over the saved choice. The discovery's "the list matches the writers" misses `.launched`.
Fix, decision bullet 2: "...never derived from a grouping: `launched` and the launch's `appRulesChanged` leave the core's profile nil until the launch's profiles event, so either one in the list would save nil over the stored choice. a1281ea8 fixed the same loss for a scan before the launch with the `isLaunched` guard, which stays in the step."

## Nit

**n1. Where the policies live.** Two private Engine functions cannot be table-tested from `KokoPlatformTests`, so they would need `package` either way. Nothing in `Sources/` extends `Event` today. Platform code classifies events with statics on the type that reads them (`EventLogLine.level(for:)`), and a `package` extension on `Event` is also visible to `KokoSpaces`. Both shapes are fine. Name the choice in the Issue so two agents build the same file: `Event+EnginePolicy.swift` with `package` properties, as the discovery has it.

## Checked by reading
- The two lists (`:531`, `:559`). `renumberRuleSettings` returns false when no number moved, and a missing workspace counts as a move to nil (`Engine+Settings.swift:224-235`). The only number writer is `Reorder.swift:67`. Workspaces are removed only at `Delete.swift:78` and `Switch.swift:274`. A mint moves nothing (`Switch.swift:223-235`). No platform test sends `cancelNewWorkspace`, and neither does the random run. `Event` has 53 cases.
- a1281ea8: +4/-2 in `Engine.swift` (the guard and a comment), +67 in `EngineProfilesTests`.
- Size: one new file, two edits, two tests. Fits one run.
- Not checked: whether bug 10's fix keeps rules keyed by number at all. If it does not, the re-sync property changes with it.
