# Issue tracker: Local Markdown

Issues and specs for this repo live as markdown files in `.scratch/`.

## Conventions

- One feature per directory: `.scratch/<feature-slug>/`
- The spec is `.scratch/<feature-slug>/spec.md`
- Implementation issues are one file per ticket at `.scratch/<feature-slug>/issues/<NN>-<slug>.md`, numbered from `01`, never a single combined tickets file
- Triage state is recorded as a `Status:` line near the top of each issue file (see `triage-labels.md` for the role strings)
- Comments and conversation history append to the bottom of the file under a `## Comments` heading

## E2E sign-off for Issues that touch the desk

- A koko Issue whose change a person would see on the desk (windows moving, showing, hiding, snapping; workspaces, zones, variants, seats, hotkeys, displays) carries one `E2E:` line in its acceptance criteria, above `## Comments`, naming the profiles and scenario ids it must pass from the Scenario catalogue in `.scratch/archived/real-e2e/spec.md`, for example `E2E: quick, day-02`. It names the scenarios that cover the change, never only `full`. The line is a plain line starting at column 0, not a checkbox, and it takes the place of the old "Manual check after install" box. Desk behaviour that only hands can check points at `docs/manual-checks.md` instead.
- An Issue that does not touch the desk (docs, unit-tested core logic with no live effect, the harness's own self-tests) has no `E2E:` line.
- A relay build cannot run the live suite. After the merge, the Issue stays `ready-for-human` until the owner's AFK run (`cd e2e && E2E_LIVE=1 bun run e2e --issue <path>`) posts the report path in its Comments:
  `- <date>, e2e run <runId>: ~/Library/Application Support/koko-spaces-e2e/runs/<runId>/report.md, <verdict>; <ids> PASS`
  Only then does it become `resolved`. A FAIL becomes a `needs-triage` Issue (koko bug, harness bug or drift), and the Issue stays `ready-for-human`.
- `bun run e2e --issue <path> --list` shows what the line resolves to without touching the desk.

## When a skill says "publish to the issue tracker"

Create a new file under `.scratch/<feature-slug>/` (creating the directory if needed).

## When a skill says "fetch the relevant ticket"

Read the file at the referenced path. The user will normally pass the path or the issue number directly.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a file with one **child** file per ticket.

- **Map**: `.scratch/<effort>/map.md` (the Notes / Decisions-so-far / Fog body).
- **Child ticket**: `.scratch/<effort>/issues/NN-<slug>.md`, numbered from `01`, with the question in the body. A `Type:` line records the ticket type (`research`/`prototype`/`grilling`/`task`); a `Status:` line records `claimed`/`resolved`.
- **Blocking**: a `Blocked by: NN, NN` line near the top. A ticket is unblocked when every file it lists is `resolved`.
- **Frontier**: scan `.scratch/<effort>/issues/` for files that are open, unblocked, and unclaimed; first by number wins.
- **Claim**: set `Status: claimed` and save before any work.
- **Resolve**: append the answer under an `## Answer` heading, set `Status: resolved`, then append a context pointer (gist + link) to the map's Decisions-so-far in `map.md`.
