# Review: 06, the random run checks that effects and stored visibility agree

Read at 5e9bd80e. `Sources/` and `Tests/` have not changed since eb97bf0a. Nothing was built or run.

**Verdict: ready after fixes.** The rule holds at every `.restore(` and `.park(` site I read, with one suspect ordering, which the discovery did not find. The suspect the Issue does name is deliberate, and the random run cannot reach it anyway. The failure path is ambiguous.

## Major

**M1. The bar rule is deliberate, and the random run never exercises it.** Every restore frame either passes `Display.keptBelowBar` or is a zone frame inside the bar-cut visible frame:
- `frame(_:mappedOnto:)`, `Switch.swift:418-432`: "so a restore never puts a window over it and no second move follows".
- `zoneFrame`, `Accordion.swift:42`. `visibleFrame` is already less the inset (`Display.swift:5-7`).
- `rescueFrame`, `Relaunch.swift:251-257`, and the drops, `Pointer.swift:108,120,125`.

`movedBelowTop` is idempotent (`Frame.swift:41-44`). So `keepBelowBar`'s `moved != frame` guard (`Observed.swift:517-518`) skips any window another rule restored in the same step. The order is documented at `Relaunch.swift:168-169` and `Observed.swift:319-320`. Separately, every display in `RandomEvents` is built without `barTopInset` (`RandomEvents.swift:154`, default 0 at `Display.swift:13`), and the inset is not encoded (`Display.swift:22-24`). So `keepBelowBar` moves nothing in any random step, and the check cannot decide this case.

**M2. The real suspect is the observation's ordering of effects by kind.** `Observed.swift:435-437` lists `moves.filter(isRestore) + seated… + moves.filter { !isRestore($0) }`. The writes happen in another order: the comeback first (`:364-369`), then the fills' `assertDesk` (`:386-395`). Here is the failing case:
1. The comeback's switch parks window W (`Switch.swift:124-128`, via `reassertEveryDisplay`).
2. `moveIntoReturnedPlaces` (`Fill.swift:242-282`) moves W into a place of a shown workspace.
3. `assertDesk` restores W (`Switch.swift:333-345`), so the state says shown.
4. W's last listed effect is still the comeback's park, and the executor keeps the latest (`EffectDispatcher.swift:11-13`).

This needs a comeback switch, a given-back place and a burst-joined window of that process, all in one observation. I could not tell whether the generator ever produces that. The doc at `:321-322` states the order but does not cover one window in both lists. I count this as suspect, not deliberate. Also, put-backs are listed before the comeback's restores but written after them. They agree only because both compute the same frame (`:477-479` vs `Switch.swift:340-342`).

Replace the second paragraph of "Problem and evidence" with:
> The discovery and the ticket review read every site that returns a restore or a park. Each writes visibility beside its effect, and the order of effects matches the order of writes, except in one place. An observation lists the fills' and seats' restores before the comeback's parks (`WorkspaceState+Observed.swift:435-437`) but writes them after (`:364-395`). A window the comeback parks and a give-back then moves into a shown workspace would end parked on the desk while the state says shown. It is unproven that this can happen. The rule that keeps windows below the bar lists its restore first on purpose: every other restore is already below the bar (`WorkspaceState+Switch.swift:418-432`). The random run has no bar inset, so it never moves a window there.

**M3. The failure path cannot be built as written.** "Committed with that one case named as a known failure" leaves the mechanism open: `withKnownIssue`, skipping one (seed, step), or exempting one window. A (seed, step) goes stale when `RandomEvents` or any rule changes. The 20,000-step loop also stops at the first failure (`RandomSequenceTests.swift:168-171`), so after step N a known failure guards nothing for that seed. Replace the last criterion with:
> - [ ] **If it fails at the base:** the helper and its unit tests are committed as `test:`, not called from the random run. The smallest failing seed and step, with the events that lead to it, go under `## Comments`, and a `needs-triage` Issue is filed in this folder. The call is added by that Issue's fix. Nothing in `Sources/` changes here.

## Minor

**m1. Which test is unclear.** `RandomSequenceTests` has three loops: `run` (1,000 steps, `:963-973`), the 20,000-step test (`:72`) and the 8,000-step test (`:625`). Change to: "the 20,000-step test (`:72`) calls it after every step, right after the invariant block (`:167-171`), for its three seeds".

**m2. No criterion makes the check prove that it catches a fault (spec, Testing Decisions).** Two of the discovery's three planned breaks prove nothing:
- `Send.swift:169` written as shown breaks invariant 4 first.
- `Observed.swift:519` never runs (M1).

Add:
> - [ ] It is seen failing in the random run on each of two temporary edits that keep the invariants, then reverted: delete the visibility write in `WorkspaceState+Zone.swift:118`, and write the window's previous frame instead of `frame` in `WorkspaceState+Variants.swift:96`.

**m3. Optional, owner's call: the converse.** A step outside `launched` that changes a window from parked to shown, or shown to parked, should give that window a matching last move. That would catch a write with no effect, which the forward check misses. The reads I did found no deliberate case outside `takeVisibilities` and the first launch.

## Nit

- The discovery's site list misses `Relaunch.swift:242` (rescue). It agrees: `joinWorkspace` stores the rescued frame (`Membership.swift:27-30`).
- Expecting at least one "window with two effects" per seed (discovery) may never be met. Require only `windows checked > 0`.

## Verified by reading, and not

I read every `.restore(` and `.park(` site in `Sources/KokoCore` and every visibility write, `handle` (`Handle.swift:43-49` writes no visibility), the accordion pass, `quit` (`Relaunch.swift:279-284` with `ShowAll.swift:35-43`), and the window removals (`WaitingPlaces.swift:39-46`, `Membership.swift:153`), which all run before effects are built. I found no park that leaves a window stored as shown. I did not run the check, so neither M2 nor the rule's truth at the base is proven.
