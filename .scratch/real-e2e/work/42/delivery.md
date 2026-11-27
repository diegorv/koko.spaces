# Issue 42 local delivery

Catalogue preflight now rejects unsupported, unknown or aliased display roles before session creation, backup, reset or input. The native read-only display reply identifies the built-in panel; readDesk shares the checked mapping. Supported arrangement A remains required; ordinary preflight never rearranges owner displays.

Separate discovery, build and independent review records cover the issue. The reported failure was reproduced before the fix and the corrected production path plus strict negative controls passed. Review `9cddc11` approved the code with no open findings. All criteria are met.

The full configured suite passed at `9cddc11`: 1,771 Swift tests, 580 Bun tests, one compiled-native selftest skipped, zero failures, and TypeScript passed. Log: /tmp/koko-42-43-suite.log. Swift build with tests and lint passed; the modified native helper also passed swiftc typechecking without execution. No runtime source changed afterward. Local squash only, no push.

The current AW-main owner layout is intentionally not changed by this code. A new live run still needs the supported MacBook-main/AW-above preparation, or a separate expansion of the scenario model. The owner was asked which route to take; no display change or live run was started while that answer was pending.
