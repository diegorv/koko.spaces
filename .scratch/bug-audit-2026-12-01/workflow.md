# Audit workflow

1. Pin the clean baseline; read repository tracker conventions, glossary and applicable ADRs.
2. Split the source and operational flows among 20 agents, with overlapping boundary checks where state crosses layers.
3. Compare candidates with existing and archived issues; distinguish accepted limitations and explicit decisions.
4. Reproduce with real reducer/Engine/file/driver seams and synthetic inputs; use negative controls where available.
5. Challenge destructive findings independently and retain exact environmental prerequisites.
6. Draft one complete behavior fix per ticket with acceptance criteria, E2E coverage where relevant, and real blocking edges only.
7. The owner approved the to-tickets breakdown; all 14 local tickets were published as ready-for-agent. No product implementation or live E2E is included.

The owner subsequently reordered the issues by practical risk. The coverage table uses the current file numbers; each ticket records its original audit number.

## Coverage

| Lane | Reviewed flow / disposition |
| --- | --- |
| [persistence](work/evidence/audit_persistence.md) | Runtime persistence, crash and relaunch recovery — 07 |
| [settings](work/evidence/audit_settings.md) | Settings merge and variant mirror ownership — 05, 14 |
| [engine](work/evidence/audit_engine.md) | Serial event processing, effects and observation concurrency — corroborated 07; scan starvation retained below primary scope |
| [switch_send](work/evidence/audit_switch_send.md) | Switch/send/move/delete/show-all/focus — 01; known activation ticket referenced |
| [displays](work/evidence/audit_displays.md) | Display hotplug, slots, coordinates and parking — 03 |
| [profiles](work/evidence/audit_profiles.md) | Profiles and saved arrangements — corroborated 03, 08; rejected intentional startup behavior |
| [window_lifecycle](work/evidence/audit_window_lifecycle.md) | Window identity, eligibility, restore bursts and waiting places — corroborated 07; two lower-priority give-back cases |
| [variants](work/evidence/audit_variants.md) | Variants, seats, rules and numbering — 09, 10 |
| [drag_zones](work/evidence/audit_drag_zones.md) | Pointer, drag, dividers, accordion, templates and build mode — corroborated 09 |
| [socket](work/evidence/audit_socket.md) | Local socket protocol, lifecycle, authorization and deadlines — no new High; known blocked-reply issue referenced |
| [cli](work/evidence/audit_cli.md) | Parser/resolver/revision/read model — excluded documented revision contract, retained reserved-ID naming case as lower priority |
| [trust_launch](work/evidence/audit_trust_launch.md) | Trust, startup/shutdown, single instance and login — 04 |
| [accessibility](work/evidence/audit_accessibility.md) | AX/CG inventory, scan and native identity boundary — 02 |
| [ui](work/evidence/audit_ui.md) | Settings/menu/controllers/prompts/hotkeys/focus border/bar — 08 and corroborated 09 |
| [e2e_recovery](work/evidence/audit_e2e_recovery.md) | Backup, restore, files and recovery receipts — 13 |
| [e2e_ownership](work/evidence/audit_e2e_ownership.md) | Admission, process ownership, session lock and abort — 12 |
| [e2e_oracles](work/evidence/audit_e2e_oracles.md) | Scenario/DSL/oracle/report wiring and false PASS — corroborated 11 |
| [e2e_drivers](work/evidence/audit_e2e_drivers.md) | App/window drivers and native helpers — 11 |
| [ci_release](work/evidence/audit_ci_release.md) | Build/install, CI, signing/notarization and release — 06 |
| [invariants](work/evidence/audit_invariants.md) | Core state/IDs/validation and generated event sequences — no normal-input High; corrupt-counter case lower priority |

## Review boundaries

The lane reports are evidence, not an absence-of-bugs guarantee. The final triage and validation ledger override preliminary candidate severity or stale “awaiting central execution” statements in individual reports. Automated reproduction proves the code path for its fixture; real hardware frequency remains unmeasured. Shared implementation files may warrant sequencing during implementation, but are not hard correctness dependencies between independently verifiable fixes.
