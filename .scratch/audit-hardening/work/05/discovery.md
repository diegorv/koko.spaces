# Issue 05 discovery

- `e2e/src/safety/session.ts:257` runs the shared planner/executor and flattens the structured step outcomes to printable teardown lines at line 265. The session preserves the abort reason and signal separately.
- `e2e/src/report/model.ts:127` computes the run verdict from the scenarios and abort alone. `e2e/src/run.ts:263` attaches recovery lines afterward and chooses the exit at line 268. Issue 06 needs the stage outcomes at verdict time.
- `e2e/src/safety/restore.ts:203` blocks dependent work and retirement after a failed Koko files/defaults step. Entry into the files phase and a completed mutation currently have different meanings. The broader retirement rule and safe partial retry belong to Issue 07.
- `e2e/src/restore-cli.ts:123` replays the plan, prints failures and returns unsuccessful for failed steps. Keep standalone restore input-free and preserve the previously established payload, defaults and abort protections.
