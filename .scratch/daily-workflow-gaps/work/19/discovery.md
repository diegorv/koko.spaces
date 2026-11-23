# Issue 19 discovery: a variant without seats spreads windows over its zones

Owner answers 1 B, 2 overlap rule in member id order, 3 A, 4 variant change only, 5 no seat: build "What to build" as written.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:8-19` (doc of `activateVariant`) and `:41-69` (the one-pass loop): split into pass 1 (seat) and pass 2 (mapping + fallback, ascending member id, untaken zones first). New private helper in the same file for the "zone among the untaken" search (`ZoneLayout(zones:)` over untaken zones, `zone(overlappingMost:)`, falling back to all zones when none is untaken).
- `Tests/KokoCoreTests/VariantTests.swift:213-230`: the Thirds test replaced; five test-first cases and two guards added.
- `Tests/KokoCoreTests/VariantDefinitionsTests.swift:280-316`: two tests renamed, member 2 now in `zones[1]`; one new test (a hand-added "thirds" spreads when activated).
- `Tests/KokoCoreTests/RandomSequenceTests.swift:97`, `:239`, `:297`: `spreads` counter next to `variantChanges`.
- `Tests/KokoCoreTests/Support/RandomEvents.swift:249`: only if a seed reads `spreads == 0` (raise `.cycleVariant` weight; say so in Comments).
- Docs: `docs/spec/build-mode-and-templates.md:123`, `:127`, `:139`, `:217`; `docs/spec/persistence-and-recovery.md:175`, `:179`; `GLOSSARY.md:104`.

## Plan

1. Red: the five test-first VariantTests and the VariantDefinitionsTests new case; the two renamed VariantDefinitionsTests updated (red). Guards added (green before and after).
2. Implement the two passes and helper. Green.
3. `spreads` counter; check > 0 on the three seeds and every other counter still > 0.
4. Docs and glossary.

Taken set: every zone id in `incoming.placements` (`.zone`, any display) after pass 1, plus every `incoming.seats` key with a non-empty list. Each pass-2 `.zone` placement inserts its zone.

## Prior art

- `VariantTests."a stacked variant and back puts each window on its side again"` (effects shape, `frame(_:_:on:)`), `:213` (appending a variant by hand with `ZoneLayout(rects:accordions:ids:)`).
- `VariantDefinitionsTests."a new definition is added with no placements..."` (relaunch + two cycles).
- Random counter: `gathers` / `variantChanges` branch at `RandomSequenceTests.swift:237-240`.

## Risks

- The random counter needs the outgoing arrangement before the change; computed in the test from `before` (active variant's arrangement, the incoming variant's placements and seats in `before`). `deleteVariant` of the active variant uses the deleted arrangement as outgoing; the counter reads `before`'s active arrangement, which is that same arrangement, so it matches.
- Replays: pass 2 is ordered by member id, so the seeds stay deterministic.

## Defaults taken

The Issue's "Defaults taken" list as written (no seat recorded, every `activateVariant` caller takes the rule, outgoing display kept, left-alone and hidden as today, stored piles kept).
