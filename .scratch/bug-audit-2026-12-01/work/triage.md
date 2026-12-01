# Consolidated triage decisions

## Kept, with explicit qualifications

- Launch loss requires a successful inventory omitting a still-running app’s window during lock or a display-less transition; frequency unknown. Running-session safeguards and the existing nil-inventory fix do not cover launch.
- Late-name restoration applies only to a pending **live replug**. Startup and manual-profile policies are intentionally preserved.
- Stale variant deletion and stale arrangement Replace require a previously queued operation between validation and execution. Both were reproduced using the real serial Engine queue.
- The malformed-rule profile wipe requires a nested type error. Fallback on read is intentional; writing the fallback over intact unrelated profiles is the demonstrated loss.
- The mirror ticket uses the revised, supported **offline** edit after two failed writes and clean quit. The earlier online-edit fixture is exploratory only. The active-state loss is recoverable from archived originals.
- Single-instance admission is proven for an unbundled first copy; conflicting real desk writes were not attempted.
- Show All/Quit recovery is a documented limitation, not claimed as a newly introduced regression. No matching open implementation ticket was found; the safety requirement to release parked windows motivates the ticket.
- Native inventory failure and protected-process admission are separate sources and gates. The native window read’s ownership and oracle symptoms are combined into one ticket.
- Nightly dispatch requires a maintainer allowed to dispatch. The proof is the actual publication predicate evaluated offline, not evidence of a malicious actor or a release incident.

## Excluded from the severe ticket set

- Startup/relaunch intentionally does not apply saved arrangements: archived display-profiles work/03 says “Not at launch or relaunch.” A red test against a different expectation was rejected.
- CLI arrangement changes are explicitly excluded from the desk revision; a preview is not an immutable arrangement target token. The `--if-rev` scenario is a design limitation, not a confirmed implementation regression.
- A workspace literally named `id:2` conflicts with selector grammar. Destructive edge case, kept as lower-priority follow-up because of the unusual explicit input.
- Scan cancellation while mouse-up events arrive faster than a delayed AX scan was reproduced. The healthy window is admitted after events stop; retained as a P2 responsiveness follow-up, not counted among persistent-loss tickets.
- Final Shift sampling, two Chrome give-back edges, offline CLI fallback under permission errors, malformed revision logging, title-only tab cleanup and interrupted install are lower-priority follow-ups in the lane reports.
- A stale member-ID counter overwrites membership, but requires an already damaged runtime file; 30,000 normal generated steps found no producer of that state.

## Existing issues referenced without duplication

- `.scratch/socket-reply-write/issues/01-a-client-that-stops-reading-holds-the-reply-write.md` already tracks a non-reading socket client.
- `.scratch/koko-activation/issues/01-activate-koko-does-not-take-the-keyboard.md` already tracks keyboard focus on a parked Chrome window after an empty-workspace switch.
- Nov 30 audit issues 11 and 12 cover canonical-file symlink recovery and ambiguous standalone-recovery harness liveness; neither is refiled.
- Nov 30 arrangement Remove confirmation is related to the new Replace ticket, but its requested behavior and target binding are distinct. It is not edited or duplicated.
- Owner-closed revoked-trust Gather behavior remains excluded.

No existing tracker item was marked resolved. Product fixes, physical monitor/session checks, and live E2E sign-off remain future work.
