VERDICT: APPROVED

## Previous findings

The readiness and desktop probes both rejected the parseable stdout prefixes that the prior review found were accepted after the collection deadline. Their errors preserved exit zero, the JSON prefix and the explicit deadline. The input driver attempted release after an incomplete receipt and propagated the original error. The ordinary timeout and full-grace escalation controls passed.

## Acceptance criteria

- [met] Start with bounded, self-cleaning real subprocess fixtures separately retaining stdout and stderr, plus a normal closed-stream control; exercise the production wrapper without bypassing its guard. — The red transcript shows both inherited-pipe regressions failing while the closed-pipe control passes. All three now pass with the real spawner and guard.
- [met] Define and enforce a total completion bound covering child termination and output drainage, preserving the full existing one-second release opportunity after SIGTERM before SIGKILL escalation. — Execution has its configured timeout, then a full 1,000 ms grace, then a shared 250 ms budget for exit acknowledgement and both readers. Fake-clock escalation tests and the retained-pipe tests cover these paths.
- [met] Stop/cancel owned readers and timers on expiry instead of merely racing a promise and leaving work behind; retain available output and explicitly report incomplete/truncated collection. — Pending reads are cancelled and release their locks even when cancellation acknowledgement stalls. Poll cancellation clears its real timer. The result names the incomplete pipe and preserves its prefix.
- [met] Bound accumulated output so a drain limit is not defeated by unlimited buffering; specify the limit and test its controlled result without an OOM stress test. — Each buffer grows to at most 4 MiB. The tests verify an exact-limit split UTF-8 character, both oversized pipe prefixes and a typed failure that cannot satisfy a desktop driver with a parseable JSON prefix.
- [met] Preserve exit/signal/timeout information and accurate pre-drain log timing. Consumers can report timeout instead of waiting indefinitely for EOF. — The log preserves the direct child's elapsed time. A pipe deadline raises IncompleteOutputError carrying the actual exit, signal, elapsed time, timeout flag, stream name and captured prefix. Both independent consumer probes now reject it. A direct timeout with complete pipes still returns its original RunResult.
- [met] Ensure fixture descendants self-terminate and verify cleanup. Do not launch native input helpers or owner apps for these regressions. — Each worker has a fixed lifetime. Each test waits for its receipt and confirms its PID has exited before deleting the temporary directory. The original guard remains in effect.

## Findings

None open.

## Verification

Reviewed `3ec2935c`. Relay found no receipt for this tree. I ran ten test files covering proc, proc-drain, poll, the timer/spawn rules, abort admission, backup, Koko readiness and the desktop and kh drivers. Eighty-six tests passed and one compiled-native selftest was skipped. TypeScript, the configured Swift build and lint, and the diff check passed. The independent reproducer is `/tmp/koko-17-independent-rereview.ts` with results in `/tmp/koko-17-independent-rereview-probe.log` and `/tmp/koko-17-independent-rereview-tests.log`. Delivery runs the full suite.
