# Twelve-issue bug audit: implementation discoveries

## Status on 2026-12-02

The fixes for [startup profile selection](issues/02-startup-active-profile.md), [unavailable window inventories](issues/03-unavailable-window-inventory.md), [missing variants](issues/06-missing-variant-apply.md), [batched accordion arrivals](issues/07-accordion-batched-newcomers.md) and [Escape in variant prompts](issues/08-variant-prompt-escape.md) shipped. Their tickets record automated checks and await owner sign-off on macOS. The Escape ticket also calls for a physical keypress in both name prompts.

The [arrangement removal guard](issues/01-arrangement-removal-profile.md) and its two-profile in-memory regression shipped. The ticket remains open for persisted-state and desk assertions, a disconnected-combination test and an update to manual check 16. The [desk-report harness ticket](issues/10-unwired-desk-oracles.md) is resolved. The issue table below links each ticket's current status and acceptance checklist.

## Scope and evidence

On 2026-11-30, the audit prepared twelve implementation issues from source revision `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. Discovery used branch `audit/deep-dive-12-issues` in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-bug-audit` while the original checkout stayed on `main`.

Discovery changed Markdown only. The team traced the reported code paths through static inspection. No app, build, unit test, E2E, probe, or desktop operation ran during discovery.

Each issue used three distinct agents: `dNN_evidence` traced and challenged the cause, `dNN_validation` independently reviewed contracts and regression seams, and `dNN_synthesis` reconciled the two against the code and wrote the final issue and discovery. The first two roles ran concurrently across all twelve workflows; synthesis followed their outputs. Total: 36 subagents, three per issue, scheduled within the concurrency limit.

The final discovery files follow [the requested reference](../archived/real-e2e/work/06/discovery.md): Files that change; Plan (test first, one commit each); Defaults taken; Risks / not done. The [workflow](workflow.md) records the task constraints and role ownership.

## Implementation entry points

Start with the issue, then its discovery. The evidence and validation files retain the reasoning and any rejected alternatives. The final discovery chooses the implementation contract if the earlier analyses disagree.

| ID | Issue | Discovery | Source trace | Regression design |
| --- | --- | --- | --- | --- |
| 01 | [Bind arrangement removal to the confirmed profile](issues/01-arrangement-removal-profile.md) | [Plan](work/01/discovery.md) | [Evidence](work/01/evidence.md) | [Validation](work/01/validation.md) |
| 02 | [Preserve the selected profile during startup](issues/02-startup-active-profile.md) | [Plan](work/02/discovery.md) | [Evidence](work/02/evidence.md) | [Validation](work/02/validation.md) |
| 03 | [Preserve membership when the full window inventory is unavailable](issues/03-unavailable-window-inventory.md) | [Plan](work/03/discovery.md) | [Evidence](work/03/evidence.md) | [Validation](work/03/validation.md) |
| 04 | [Recover runtime state with duplicate workspace numbers](issues/04-duplicate-workspace-recovery.md) | [Plan](work/04/discovery.md) | [Evidence](work/04/evidence.md) | [Validation](work/04/validation.md) |
| 05 | [Keep distinct monitor combinations under distinct saved keys](issues/05-display-combination-collision.md) | [Plan](work/05/discovery.md) | [Evidence](work/05/evidence.md) | [Validation](work/05/validation.md) |
| 06 | [Keep skipped display assignments when a saved variant is missing](issues/06-missing-variant-apply.md) | [Plan](work/06/discovery.md) | [Evidence](work/06/evidence.md) | [Validation](work/06/validation.md) |
| 07 | [Lay out simultaneous newcomers from the final accordion stack](issues/07-accordion-batched-newcomers.md) | [Plan](work/07/discovery.md) | [Evidence](work/07/evidence.md) | [Validation](work/07/validation.md) |
| 08 | [Give variant name prompts their Cancel shortcut](issues/08-variant-prompt-escape.md) | [Plan](work/08/discovery.md) | [Evidence](work/08/evidence.md) | [Validation](work/08/validation.md) |
| 09 | [Complete Cancel when hotplug consumes the last hidden workspace](issues/09-cancel-workspace-hotplug.md) | [Plan](work/09/discovery.md) | [Evidence](work/09/evidence.md) | [Validation](work/09/validation.md) |
| 10 | [Connect the four desk checks to production reports](issues/10-unwired-desk-oracles.md) | [Plan](work/10/discovery.md) | [Evidence](work/10/evidence.md) | [Validation](work/10/validation.md) |
| 11 | [Refuse unsupported configuration links before modifying owner state](issues/11-backup-settings-symlink.md) | [Plan](work/11/discovery.md) | [Evidence](work/11/evidence.md) | [Validation](work/11/validation.md) |
| 12 | [Refuse recovery when process liveness is unknown](issues/12-ambiguous-process-liveness.md) | [Plan](work/12/discovery.md) | [Evidence](work/12/evidence.md) | [Validation](work/12/validation.md) |
| 13 | [Say why a window did not fill its waiting place](issues/13-a-window-that-did-not-fill-its-waiting-place-says-why.md), moved from `logging-audit-2026-12-02` Issue 30, `needs-triage` | none | none | none |

## Original integration plan

At discovery, the team proposed an isolated implementation worktree per issue and the following order for integrating changes to shared files.

- Startup and persistence: land 02 before the broader observation lifecycle work in 03. Land 04 before 05 if both touch the runtime codec. These are integration preferences; each defect has an independent regression.
- Saved arrangements: review 01, 05 and 06 together when merging because they touch the same feature. Preserve the distinction between UI confirmation identity, combination encoding and assignment eligibility.
- Geometry and prompts: 07, 08 and 09 can proceed independently. Retain the ordinary Cancel, seat/rule, and global build-mode Escape controls.
- Harness safety: prioritize 12 and 11 before wiring 10. Review their changes to session, recovery and guard fakes together. None of these discoveries grants permission to run the live harness.

Desk-changing tickets specify their `E2E:` scope and record the owner's sign-off under the [repository tracker convention](../../docs/agents/issue-tracker.md).

## Findings refined by the deep dive

- 08 and 10 have prior archived mentions. This audit makes their current implementation paths actionable; it does not establish that all twelve findings were previously unknown.
- 01 needs the profile check at queued mutation time. Checking only the alert before starting its asynchronous action leaves another race.
- 03 distinguishes a successful empty inventory from an unavailable full read. The latter needs retry and preservation at launch as well as during normal observation.
- 05 can migrate surviving records, but it cannot reconstruct an arrangement already overwritten by a key collision.
- 06 must protect skipped slots from indirect swaps as well as direct assignment.
- 08 adopts the narrow prompt-specific Cancel behavior and leaves the broader policy for global Escape outside this issue.
- 09 changes an intentional historical no-op: if no hidden destination remains, the final plan allocates a replacement on Cancel while preserving the peer display. This is an explicit behavior decision, not a claim that the old reducer violated its own guard.
- 11 chooses refusal for unsupported file types before touching the owner's session. Full symbolic-link backup support is outside this fix.
- 12 requires positive evidence of absence or changed process identity. A timeout alone grants no recovery ownership.

## Discovery deliverables

Each issue links its original discovery, source trace and independent validation plan. Later delivery records and acceptance results belong in the issue.
