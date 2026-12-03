# Review: 10, one pure decision says how the settings follow an Event

Read at 4b014d58. `Sources/` and `Tests/` are unchanged since eb97bf0a. Nothing was built or run. The complexity numbers come from Lizard 1.26.1 (`-Ecognitive`) on scratch copies of `Engine.swift`, edited by hand; they are estimates.

**Verdict: drop**, or replace it with the smaller shape in B1. Its facts hold, but the extraction does not reduce the step's complexity, and the gate meant to catch that cannot.

Counts: blocker 1, major 3, minor 3, nit 1.

## Blocker

**B1. It does not pay for itself.** `process` (`Engine.swift:452`) scores 43 at HEAD, the spec's baseline. With Issue 05's two switches it drops to 40. Deleting the whole settings part from that copy gives 37, so the part is worth about 3 points. Replacing it with the discovery's shape (`decide`, then an `if let` per patch field, the before-set write, the re-handle, and the two after-writes) gives 44: higher than today. After Issue 05, the settings part is three statements, each behind a named helper. The `Result` restates a schedule that never changes (rules and profiles always before the state write, variants and the profile always after) as two sets, and then needs row (i) to test a combination the type allows but nothing produces. `Optional<String?>` adds a double optional. The tangle moves into a type; it does not shrink.
Smaller shape, if the owner wants a pure, unit-tested piece: the only real logic is "which number moved" (`Engine+Settings.swift:225-229`). Make it a core query, say `WorkspaceState.numberChange(from before:)`, with KokoCoreTests rows for a free move, an exchange seen from either side, a delete (to nil), an unnumbered workspace into a number (nil to n), a mint (no change) and a cancel (to nil). `renumberRuleSettings` calls it, and the step and its moments stay as they are. That is half a run. Whichever way: point Issue 11's `Blocked by` at 09 and drop its bullet "If Issue 10 leaves…" (`issues/11:4, :8, :17`).

## Major

**M1. The gate cannot be run as written.** `scripts/health.sh` prints only Lizard's cyclomatic CCN, and only for functions over 10 (`health.sh:42-44, :136-158`). It has no cognitive number. Two functions are named `process` (`Engine.swift:446`, `:452`), and the Issue does not say at which commit to measure. Removing log-architecture 04's spans from a copy that has 05's edits gives about 29, so "under 15" will not fire. The step then goes ahead and goes up.
Fix, if the Issue is kept: "Run `lizard -Ecognitive -l swift Sources/KokoPlatform/Engine/Engine.swift` and read the row of the private `process(_:scanAskedAt:foreground:)`, at the commit where 05, 09 and log-architecture 04 have merged. Measure again after the extraction. If it does not go down, revert and close as `wontfix` with both numbers." Record both in the README's Measures table.

**M2. "At the same moments as today: the renumber's save … before the state write" fixes the old order in place.** Changing that order is what bug-audit-2026-12-01 Issue 10 exists to do ("the settings write lands before the runtime write"). README :34 says the moments are the ones bug 10 leaves; the Issue text does not, and an agent may put the old order back.
Fix, What to build: "…at the moments the step has at its base, after `bug-audit-2026-12-01` Issues 10 and 14, which Issue 09's test pins."

**M3. "The call that saves the variants stays as it is: the save itself decides" reads as "always call it".** `writeSettings` has effects even when it writes nothing. It chains a `settingsWriting` task (`Engine+Settings.swift:274-277`). Before the launch it may run `prepareVariantLaunch` (`:280`). It may queue a mirror retry (`:293-294`). Today the step calls it only when `settings.variants` changed (`Engine.swift:551`).
Fix, decision bullet 4: "The step calls `writeSettings([.variants])` only when the variant definitions changed, as today. `writeSettings`, not the decision, then decides from the mirror whether `.variants` is written (`Engine+Settings.swift:290-303`)."

## Minor

**m1. The test rows are incomplete, and two lists disagree.** AC 1 says "one row per case in the discovery's list" and then gives a different list. Missing from both or from one: an exchange seen from either side (the first workspace that moved names the change, `:225-229`); an unnumbered workspace into a freed number, which drops the rule (`EngineRequestTests.swift:2881`); the launch's `appRulesChanged` right after `launched`, with the core's profile nil, which gives no profile patch (the reason for Issue 05's explicit list); `displayProfilesChanged` choosing a profile (`EngineProfilesTests.swift:167`); the same profile, which gives none; an unlaunched state, which gives no variants patch (`Engine+Variants.swift:12`). The quit row has no expected value either. Fix: make AC 1's list the full one, and state the quit row: "a variants patch, whose write the Engine skips in the quit branch".

**m2. "Resolved" is the wrong wait.** Bugs 10 and 14 carry E2E gaps and need an owner sign-off before `resolved`. Fix: wait for them to merge.

**m3. Stale docs if the helpers go.** `CommandResolver.swift:455-457` names `Engine.renumberRuleSettings`, and `Engine+Variants.swift:4-10` carries the variants rule. Add both to the files that change.

## Nit

**n1.** The discovery lists `setAppRule` (`:57`) as code that can change the settings mid-step. Only tests call it (`:48-50`). The patch argument still holds through `restoreDefaultHotkeys` (`:245`), `restoreDefaultAppearance` (`:254`), the template edits (`Engine+Templates.swift:60, :89, :107`) and the mirror receipt (`Engine+VariantRecovery.swift:115`).

## Checked by reading
- Only `process` calls `updateVariantDefinitions` (`:525`) and `renumberRuleSettings` (`:532`). `AppRule.renumbered` and `DisplayProfile.renumbered` are pure.
- The step suspends at `Engine+RuntimeState.swift:49`. Only main-actor Settings-window setters and the mirror receipt can run in that gap. `state` and `settings.activeProfile` change only on the loop (`process` callers `Engine.swift:387, :388, :447, :701`; `profileReply` runs through `perform`). So a patch is safe and a whole value is not.
- One call is enough. The two lists are disjoint (`:531`, `:559`). The re-handle touches only `appRules`, `displayProfiles`, `activeProfile` and `savedArrangements` (`Handle.swift:145-180`). `variantDefinitions` reads workspaces and display ids (`WorkspaceState.swift:135-137`). The re-handle does not change `isLaunched`.
- "Six feature commits": `git log -L 525,565` shows seven settings commits (bde504db, bc08906a, bc5e2fc0, a80d0eac, 98c7e929, 92c12568, a1281ea8).
- Waits: log-architecture 04 (its `changed` point sits after the re-handle) and bugs 10 and 14 are the right ones. No other ready-for-agent Issue under `.scratch/` edits these lines.
- Not checked: how bugs 10 and 14 reshape these writes. Their fixes may change what any decision would return.
