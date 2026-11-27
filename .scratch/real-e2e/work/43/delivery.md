# Issue 43 local delivery

The seeded-settings oracle accepts only a canonical, case-insensitive UUID for the known optional variantMirrorReceipt field. Malformed values, changed seeded settings and unrelated additions still fail. The archived displaced settings from the failed live run now pass the production oracle.

Separate discovery, build and independent review records cover the issue. The reported failure was reproduced before the fix and the corrected production path plus strict negative controls passed. Review `9cddc11` approved the code with no open findings. The live checkpoint is an owner-only criterion and remains not met, with ready-for-human status; no fake test is claimed as live proof.

The full configured suite passed at `9cddc11`: 1,771 Swift tests, 580 Bun tests, one compiled-native selftest skipped, zero failures, and TypeScript passed. Log: /tmp/koko-42-43-suite.log. Swift build with tests and lint passed; the modified native helper also passed swiftc typechecking without execution. No runtime source changed afterward. Local squash only, no push.

The current AW-main owner layout is intentionally not changed by this code. A new live run still needs the supported MacBook-main/AW-above preparation, or a separate expansion of the scenario model. The owner was asked which route to take; no display change or live run was started while that answer was pending.
