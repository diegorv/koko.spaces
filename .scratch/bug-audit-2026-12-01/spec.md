# Severe workflow bug audit — 2026-12-01

Audit of the whole current project at `8a893529923ce3ef7d343f73a1893a4cae272249`, requested with up to 40 subagents and the `to-tickets` skill. Twenty subagents reviewed separate flows; the coordinator deduplicated, challenged and reproduced their findings. No production fixes were requested or applied.

The published backlog contains **14 High-impact tickets**, each with explicit triggering conditions, independent acceptance criteria and no correctness blockers. None is classified as a demonstrated P0. High priority reflects loss of configuration, wrong-target destructive actions, loss of window recovery, unreliable E2E safeguards, or wrong official distribution; it does not imply common occurrence. All fourteen have deterministic synthetic or isolated evidence. Some require a rare fault or race, stated in their individual tickets.

Execution order follows plausible day-to-day exposure first and rare combinations last. Issue filenames now run from 01 to 14 in that order; the original audit number is retained in each issue. This prioritization is qualitative, not a measured frequency estimate.

- [Numbered ticket breakdown](breakdown.md)
- [Workflow and 20-lane coverage](workflow.md)
- [Commands, results and reproduction ledger](work/validation.md)
- [Rejected candidates, existing issues and limitations](work/triage.md)

The repository tracker is local Markdown under `.scratch/<effort>/issues/`. The owner approved all fourteen tickets in the explicitly invoked skill’s breakdown review. They were published in `issues/` with status `ready-for-agent`. Commit `3c4a00f2` has since resolved ticket 06; implementation and owner sign-off for the other 13 are still open. See the [breakdown](breakdown.md) for current status. Existing issues were not edited or closed.
