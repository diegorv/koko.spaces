# Local Markdown issue tracker

## Create or fetch an Issue

Keep each feature in `.scratch/<feature-slug>/`. When a skill asks you to publish a spec, write `spec.md` in that directory. For an implementation Issue, create one file per ticket at `issues/<NN>-<slug>.md`, numbering from `01`. To fetch a ticket, open the supplied path or find its number in the feature's `issues/` directory.

Give each Issue a `#` title. Near the top, put these fields on their own lines, starting in column 0. Relay reads the literal Markdown field names, including the asterisks.

```markdown
**Status:** ready-for-agent
**Blocked by:** none
```

Use the appropriate [triage label](triage-labels.md). For dependencies, replace `none` with the blocking Issue numbers, for example `01, 03`. Append comments and conversation history under `## Comments` at the end of the file.

## E2E sign-off for Issues that touch the desk

When runnable scenarios cover a change on the desk, name the specific scenario IDs in the Issue's acceptance criteria. Put them on exactly one plain line starting in column 0 above `## Comments`, for example `E2E: quick, day-02`. Separate profiles and scenario IDs with commas. For each criterion that needs a person at the desk, link the specific [manual check](../manual-checks.md) in the acceptance criteria. A mixed Issue needs both the line and the link. Omit the `E2E:` line for manual-only Issues and for changes with no live desk effect, such as documentation or harness self-tests.

From `e2e/`, use `bun run e2e --profile full --list` to find runnable scenario IDs. A profile lists unwritten scenarios as `SKIP not written yet`. Naming one of those IDs explicitly makes the runner reject the selection. Use `--issue` only for an Issue with an `E2E:` line. Check its selection with `bun run e2e --issue <path> --list`. Relative Issue paths start at the repository root. Both listings leave the desk untouched.

After merge, keep the Issue at `**Status:** ready-for-human` until the owner completes every required desk check. Record the evidence under `## Comments` in the active Issue.

- For a manual check, follow the linked procedure and record the date, installed build (`koko --version`), steps actually performed and observed outcomes.
- For an Issue with an `E2E:` line, run `E2E_LIVE=1 bun run e2e --issue <path>` from `e2e/` outside the relay build. If preflight refuses the run, it exits with code 2 before writing a report. Record the refusal output and its suggested fixes.
- When the runner prints a report path, record that path, the overall verdict and each required scenario's status as reported. For an `ABORTED` run, record the abort reason and identify any required scenarios that never ran. If the run stopped before the first scenario, list all required IDs as unrun and omit scenario statuses.

```markdown
- <date>, e2e run <runId>: <printed report path>, <overall verdict>; <scenario ID> <status>, ...
```

Set `**Status:** resolved` when the recorded observations satisfy every required manual criterion and, if the Issue has an `E2E:` line, the report shows `PASS` for the run and for every scenario that ran. A row a profile brings in that reports `SKIP not written yet` does not block sign-off. A scenario ID named explicitly is always written, because the runner rejects unwritten IDs. On an E2E FAIL, file a separate `needs-triage` Issue for the koko bug, harness bug or drift.

## Wayfinding operations

For `/wayfinder`, keep Notes, Decisions-so-far and Fog in `.scratch/<effort>/map.md`. Each child has one question in `.scratch/<effort>/issues/NN-<slug>.md`, numbered from `01`. Record its type on a `Type:` line using `research`, `prototype`, `grilling` or `task`. List its dependencies in the `**Blocked by:**` field.

Take the lowest-numbered open, unclaimed child whose dependencies are all `resolved`. Set `**Status:** claimed` and save before starting work. To resolve it, append the answer under `## Answer`, set `**Status:** resolved`, and add the finding and a link to the child under Decisions-so-far in the map.
