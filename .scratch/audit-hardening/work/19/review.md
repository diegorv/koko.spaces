VERDICT: APPROVED

## Acceptance criteria

- [met] Define the evidence and ordering that qualifies a newer foreground intent in the sequences below. Preserve current behavior for ambiguous notifications and state that limitation; a complete taxonomy of Accessibility events is out of scope. — The switching spec requires a new workspace activation and a fresh observation corroborating the originating PID and shown window. It retains the original notification order through replacement scans. AX-only and uncertain signals keep existing bookkeeping.
- [met] Specify outcomes for old observation after explicit focus, old activation before switch, genuine activation after switch, and background main/focused-window notifications. — The switch table gives separate expected window-system calls for all four sequences. The old activation retains its age and still passes through the existing stale-park rejection.
- [met] Cover observation-before-activation where the accepted activation produces no focus-state delta, and pending activation of Koko itself. — Two table rows cover a matching B already recorded by the observation and a waiting activation on Koko’s own lane. Neither requires a focus-state delta.
- [met] Distinguish pending focus cancellation from a focus operation already issued to macOS; do not promise retroactive cancellation. — The parking spec limits cancellation to queued effects before the Engine’s persistence suspension. Its in-flight control permits an issued call to finish and preserves required moves.
- [met] Provide deterministic event sequences and expected calls suitable for fake-window-system tests; identify any platform assumption needing a separate hand check. — Eight event sequences specify the fake restore, focus and activation calls. The spec identifies the outstanding owner hand check for Cmd-Tab and the ordering of Koko-generated feedback.
- [met] Record the bounded contract for Issue 20. Obtain owner approval only for an actual ambiguous product-policy change; this ticket must not expand into a general focus redesign. — The evidence rule applies to superseding pending keyboard effects. The existing shown-member activation, ambiguous AX bookkeeping and restore ordering supply the product decisions. The two specs define sufficient behavior for Issue 20.

## Findings

None.

## Verification

Reviewed the contract at `870cc76d` against Issues 19 and 20. Traced the trigger distinction in LiveObservationTriggers, scan replacement and activation age in Engine+Observing, stale rejection and pre-persistence ordering in Engine.process, the shown-member reducer branch, and the pending/current split across dispatcher lanes. An issued focus creates at most one feedback expectation per PID. A matching notification consumes it, a confirmed different foreground activation after the call clears it, and stopping services clears all outstanding evidence. The contract explicitly covers a genuine same-app activation that remains indistinguishable from feedback.

Checked both relative links and their destination headings. The branch changes Markdown only. `git diff --check main...HEAD` passed. Issue 20 owns runtime implementation and deterministic fake-system tests. The unverified platform assumption concerns the actual ordering of notifications during the documented owner hand check.
