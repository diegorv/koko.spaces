VERDICT: CHANGES_REQUESTED

## Acceptance criteria

- [met] Preserve structured recovery outcomes through the session, report and process exit instead of deriving success from diagnostic strings. — The session projects plan outcomes into typed categories and statuses. Both renderers and the process exit consume that model.
- [not met] Passing scenarios plus a failed essential recovery stage produce the unsuccessful overall result approved in Issue 05, including when recovery throws. — Import failures and thrown release errors are reported correctly. The production runner still returns PASS/0 after an incomplete input-release receipt, as shown in finding 1.
- [not met] Keep scenario verdicts/counts separately visible, together with failed recovery steps, pending work and actionable leftovers in both Markdown and JSON reports. — Scenario counts and the scenario verdict remain visible. The partial-release probe shows complete in both reports and offers no pending action for the unconfirmed release.
- [met] Preserve abort precedence and signal exit semantics; do not overwrite the original abort reason with cleanup failures. — Runner tests cover owner abort, SIGINT/130, SIGTERM/143 and a scenario exception followed by SIGTERM and failed release. The first reason survives.
- [met] Distinguish optional cleanup leftovers from essential owner-state restoration according to Issue 05, retaining their diagnostics and the approved exit behavior. — Optional cleanup alone keeps the scenario result with the leftover shown, and standalone optional execution failure returns 1. A failed retirement gives CHECK unless an abort or failure takes precedence.
- [met] Test the production runner's externally visible report and exit result with fake recovery failures, not only a standalone verdict helper. — The runner tests read its actual Markdown, JSON and exit result from temporary homes across import, thrown release, optional, retirement and abort cases.

## Findings

1. **Major** — `e2e/src/run.ts:232` discards the list returned by `kh.releaseAll()`. The native helper adds an entry only for an event it actually created and posted (`e2e/native/kh/Release.swift:101`). In the probe a failed input left `inputMayBeHeld: true`, and a successful helper exit reported only `["ctrl"]`. The runner marked release complete, retired the record and published PASS/0. Validate the release receipt against the required release targets, keep an unconfirmed release essential and pending, and add a runner regression that checks both reports, exit and pending state. Use a complete synthetic receipt for the success control.

## Verification

I reviewed commit `39e94909` against `c138a558`. No existing relay receipt covered this rebased tree. I ran 16 targeted test files: `run`, `restore-cli`, `abort-admission`, `drivers/{wire,apps,kh}`, `core/guard`, `safety/{fs,koko-life,restore,signals,rehome,session,backup}`, `report/report` and `probe/p14-run`. The result was 288 passed, one compiled native selftest skipped, zero failures. TypeScript, Swift build with tests, and lint passed. Full-suite verification belongs to delivery.

The independent probes used the production runner and standalone CLI with FakeMac and temporary homes. Reproduce from `e2e/` with `bun /tmp/koko-0607-review-probe.ts`. The output is in `/tmp/koko-0607-review-probe.log`. The targeted test and build/lint logs are `/tmp/koko-0607-review-tests.log` and `/tmp/koko-0607-review-build-lint.log`.
