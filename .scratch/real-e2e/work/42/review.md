VERDICT: APPROVED

## Acceptance criteria

- [met] Exercise the production preflight/role resolution with the captured AW-main topology and a supported arrangement-A control. — The production runner selects build-01, reads the independently supplied macOS and Koko display metadata and exits 2 with the AW as main. The prepared quick-profile control reaches its selected steps. An independent replay of the archived display metadata reproduced the refusal and a prepared control returned distinct keys.
- [met] Refuse unsupported or aliased roles before backup, fresh-state removal, window movement or input; identify the actual main display and the required preparation. — createSession.run checks all preflight results before onStarted and the run lock. The runner regression confirms the named main display and preparation, an untouched fake Koko, zero input or backup commands and an absent run directory.
- [met] Require MB and AW to be distinct; do not silently reinterpret one physical display as both roles. — The shared role check joins two distinct UUIDs to unique Koko keys and checks the main flags, the built-in panel, the external model and its position. Both preflight and readDesk require that result. The optional probe selector also declines the named AW when it is main.
- [met] Do not rearrange the owner's displays automatically as a workaround, relax scenario assertions or claim later scenarios ran when their start failed. — The preflight reads the two display inventories. The regression verifies that the unsupported desk never reaches the scenario, creates a report or issues a display change. The existing first-launch workspace assertions are intact.

## Findings

No open code findings.

## Verification

Reviewed the runtime diff at `57328391` and checked the native CoreGraphics built-in flag against its TypeScript consumer. Relay check-records reported a passing command at this tree for seven test files covering the runner, scenarios, probes, preflight, seed and kh. It also recorded a successful compile-only native helper typecheck. I cited those seven files and ran four additional probe/build test files independently (30 passed, zero failed). TypeScript, configured Swift build and lint, and diff checks passed. I exercised the production role and seed functions against the captured 20261126-193859-2820375 artifacts, including positive and negative controls. The full suite belongs to delivery.
