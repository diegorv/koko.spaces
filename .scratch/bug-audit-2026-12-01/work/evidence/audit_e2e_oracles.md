# Investigation of E2E selection, scenario execution, oracles and run verdicts

Commit `8a893529`. Tested with the real runner, session, CLI adapters and report code over FakeMac. No real desktop input, commands against the installed application or owner-data changes.

## P1 in the E2E harness: unavailable native window census permits a false PASS

Consolidate with the driver finding in `drivers-inventory-repro.ts` (wrong owner Chrome window registered and closed). Both flows lose the distinction between an unavailable census and a successful empty list at the same native boundary.

- `e2e/native/kh/Windows.swift:40–43` converts an unavailable whole CoreGraphics list to an empty array. `windowsList` packages it into a normal successful reply at lines 235–254.
- `e2e/src/run.ts:252–259` passes the rows directly into the scenario's desk checks. `e2e/src/safety/session.ts:293–300` can record an unavailable reader as CHECK only if the reader throws. The empty array follows the successful branch. `e2e/src/oracles/desk.ts:77–99` iterates zero owner windows and records “none moved.”
- A fixture records Notes window 900 at x=40, then moves it to x=400 without permission in the last step. No later check or recovery has to observe that window in this fixture. The normal census gives the expected FAIL. Returning the helper's observed data shape for native failure on the second read leads to a clean PASS. The runner and its report were exercised end-to-end over a fake OS. Native nil handling was verified statically, and its frequency on an actual Mac was not measured.
- `bun tmp/audit-2026-12-01/repro-oracle-inventory.ts` exits 1 (intended failing regression). Output on this commit:

      {"unavailable":false,"reads":2,"exit":1,"verdict":"FAIL","ownerWindowX":400,"row":"FAIL"}
      {"unavailable":true,"reads":2,"exit":0,"verdict":"PASS","ownerWindowX":400,"row":"PASS"}

The November 30 audit's Issue 10 was delivered. Its work/10/discovery.md explicitly deferred nil versus empty in the native kh reader. The November 30 Issue 03 fixed the application's separate Swift platform reader. Neither delivered fix covers the helper.

Acceptance: retain successful empty censuses as empty, propagate an unavailable native whole-list read to the reader's typed failure, never register a new owner-app window from an unknown initial census, and surface CHECK/nonzero for the final scenario sample when window geometry cannot be verified. Keep the valid-census failing control and a valid empty census control.

## Lower priority or excluded

- `e2e/src/safety/session.ts:287–289` and `e2e/src/oracles/desk.ts:83–85` first establish the frame baseline after step one. A first-step owner move is undetected. This exact limitation is explicitly deferred by November 30 work/10/discovery.md and reflected by `e2e/src/run.test.ts:681–685`. Not an independent P1.
- `e2e/src/selection.ts` allows filters that match zero scenarios and `e2e/src/report/model.ts:109–115` returns PASS for an empty list. This can produce misleading exit 0 with a mistyped filter. The zero executed scenarios are visible in the report, and the tracker requires explicit scenario PASS in sign-off comments. No independent P1.
- Unwritten profile rows, explicit per-scenario SKIP, quick cuts and the build-01/harness-00 desk opt-outs have documented behavior. No P0.
