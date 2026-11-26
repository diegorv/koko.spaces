# Issue 11 discovery

- `CommandResolver.swift:685` resolves workspace, variant, then zone. Validate the one-based number against the collection count before subtracting. The existing zone resolver at line 211 provides the safe pattern. Keep the lookup order and error choices from `resolveSeat`.
- The reducer seat helper in `WorkspaceState+Seats.swift:21` also indexes a one-based zone. Ensure its documented no-op on an invalid direct event remains total.
- Use the existing `CommandResolverTests.swift:484,1772` and `EngineRequestTests.swift:2799` seams to verify defensive range handling, upper/lower bounds, nonexistent workspaces/variants, dry-run, successful inactive-variant seating and zero side effects. Decode a request in memory and inspect the reply, state, recorded writes and effects with local unit-test objects.
- Update the CLI contract for controlled no-such-zone errors. The issue has no owner-run E2E line.
