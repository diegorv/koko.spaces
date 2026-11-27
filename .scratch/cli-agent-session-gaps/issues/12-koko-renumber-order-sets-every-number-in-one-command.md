# 12: `koko renumber --order` sets every number in one command

**What to build:** The owner asked to rotate the numbers 5 → 2, 2 → 3, 3 → 4, 4 → 5. `koko renumber` only exchanges two numbers (`WorkspaceState+Reorder.swift:40-56`), so the agent worked out three swaps with `id:` selectors and chained three revisions. With this Issue, one command takes the full order. The resolver turns it into a series of `renumberWorkspace` events in one mutation, with one `--if-rev` check up front (`Engine.swift:490-520`).

**Files:** Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoPlatform/Engine/Engine+ReadModel.swift, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, docs/spec/cli.md, docs/spec/workspaces.md, skills/koko/SKILL.md

**Blocked by:** none

**Status:** wontfix

**Notes:**

- Each `renumberWorkspace` event already moves rules, preferred displays, variants and default names (`AppRule.renumbered`, `Engine.renumberRuleSettings`, `Reorder.swift:60-75`). So no core rule changes.
- `renumberRuleSettings` takes `.first` of the changed workspaces (`Engine+Settings.swift:123-127`). That holds only because each event is one exchange, so the order must stay a series of events, never one new event.
- The HUD and `messages` get one "X is now n" line per swap, with intermediate numbers. Consider collapsing them into one message with the final numbers.
- Surprises found along the way, with no bug (document them in the skill, not here):
  - koko cannot tell a typed "Workspace 3" from a default one.
  - A given name "Workspace 4" on workspace 2 is kept, which makes confusing pairs and `ambiguous` name selectors.
- Value: low to medium. Three swaps worked, and this saves the client the swap arithmetic.

**Owner decisions, 2026-11-27:**

- Not built. Three `renumber` swaps with `id:` selectors worked, and Issue 01's recipe covers the arithmetic.

**Questions that were asked:**

1. Syntax: positional by number (`koko renumber --order 1 5 2 3 4`: the workspace now numbered 5 becomes 2, and so on), or a list of selectors (`--order id:1 id:5 id:2 …`)?
2. What happens to unnumbered workspaces and to numbers the order leaves out?
3. One collapsed HUD and `messages` line, or one per swap?
4. Worth building now, or `wontfix` given the skill recipe?

- [ ] Test first, in `CommandResolverTests`: a rotation resolves to the series of renumbers that gives the target numbers.
- [ ] Test first, in an Engine test: after a rotation, rules, preferred displays and variants all end under the right numbers, and default names follow.
- [ ] Test first, in `CommandParserTests`: duplicate numbers, a number out of 1-9 and an unknown workspace are each a usage error or `no_such_workspace`.
- [ ] Help, specs and skill updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (ergonomics analysis).
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `wontfix`.
