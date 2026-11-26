Seven regressions ran through liveRun with the real session, runners, guard and report writer. All seven failed before the fix. The passing scenario previously returned exit 0 after defaults import, input release and retirement failures. Aborted and optional cases also lacked the structured recovery result.

The session now carries printable recovery stages to both reports. The report preserves the scenario verdict and counts, and applies abort, essential failure and retirement precedence before choosing the process exit. A failed recovery step and a skipped dependent step remain distinguishable. An exception while preparing or running recovery also yields an essential failure.

All seven regressions passed with actual Markdown, JSON and process exit checks, including SIGINT 130, SIGTERM 143 and owner input 1. The six focused test files passed 130 tests. TypeScript, Swift build and lint passed. Verification used fake process boundaries and temporary homes. Issue 07 handles durable pending work and selective retry.

## Review fixes

The partial input-release regression reproduced PASS/0 with four unconfirmed release events. The driver now checks for ctrl, alt, cmd, shift and mouse in the helper's receipt before completion can be recorded. The production-runner tests read the Markdown and JSON, check FAIL/1 and pending state, and verify a complete receipt still gives PASS/0. Both release cases passed. The coordinated matrix passed 295 tests, with one compiled native selftest skipped. TypeScript passed. Transcripts: `/tmp/koko-06-07-review-fix-red`, `/tmp/koko-06-07-review-fix-green`, `/tmp/koko-06-07-review-fix-final`.
