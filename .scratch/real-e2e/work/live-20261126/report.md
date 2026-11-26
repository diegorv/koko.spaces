# Authorized live E2E: 2026-11-26

The owner explicitly requested E2E after the audit-hardening merges and confirmed the PC was free. The run used main `2820375d`, installed as `0.1.940-2820375`, ready and trusted. Local source deliveries: 17 `98579ea6`, 19 `702f4420`, and 16/18/20 `1e4197c1`. Nothing was pushed.

Command: `cd e2e && E2E_LIVE=1 bun run e2e --profile full`.
Run: `20261126-193859-2820375`. Duration: 74.161 seconds. Exit 1, overall FAIL and scenario FAIL, no abort. Counts: 0 PASS, 11 FAIL, 0 CHECK, 6 SKIP, 0 INFO. Ten scenario FAILs are start/setup failures after the common display-role mismatch, not ten independently exercised product defects.

Report: `~/Library/Application Support/koko-spaces-e2e/runs/20261126-193859-2820375/report.md` and sibling `report.json`. Console log: `/tmp/koko-live-full.log`.

## Findings

- [42](../../issues/42-refuse-aliased-display-roles-before-a-live-run.md): the owner layout has AW2724HF as main. The harness maps MB to main and AW by name, so both roles use the same key. build01.c4 and c9 fail, and all ten later implemented scenarios cannot build their fresh start. Changing only the main flags in an offline copy makes the selectors distinct. No physical layout was changed for this diagnosis.
- [43](../../issues/43-accept-verified-mirror-receipt-in-seed-check.md): build01.c11 rejects the current-format variantMirrorReceipt. The pure seed checker reports exactly that one field against the archived displaced settings; removing only that field in memory clears the check. No owner setting was edited.
- build01.c10 is CHECK because AX does not expose Delete Workspace enabled state. This is already recorded in real-e2e Issue 08, comment 2026-11-25, finding 5. It is not a new product failure.
- Six catalogue scenarios are not implemented: presets-03, apps-01, day-05, koko-01, settings-01, displays-02. They were SKIP. This was not a successful full release-gate run, and no catalogue coverage or owner sign-off was granted.

## Recovery

Every recovery stage reported complete: required input release, suite app cleanup, verified files, separately verified defaults, Koko readiness, owner-window re-homing, caffeinate, run temp and retirement. All five leftovers lists are empty; no banners; pending/ is absent. The retired record is `~/Library/Application Support/koko-spaces-e2e/done/20261126-193859-2820375/`. A post-run ping reported ready and trusted on `0.1.940-2820375`. The owner was told the PC was available again before read-only triage.

An extra pre-install copy of the original three state files, defaults, live state, display listing and old app is at `/var/folders/g9/dtxqryks7kx_j19dxrqyrgph0000gn/T/koko-pre-e2e.nRRxxT`; checksums were recorded there. It is preserved evidence, not an instruction to overwrite later owner edits.

## Offline reproduction

From the repository root, run `bun .scratch/real-e2e/work/live-20261126/repro.ts red-display` or `red-seed`. Both exit 1 on the captured failure. `controls` exits 0 after changing only in-memory control inputs. These calls read the retired artifacts and invoke production pure helpers; they post no input, open no app and write no owner files. The diagnostic is intentionally retained for follow-up; no runtime fix was made as part of this run.

Audit-hardening 16/18/20 and the earlier product live sign-offs remain ready-for-human. The fake/unit suite already passed 1,771 Swift and 577 Bun tests, with one compiled-native skip, plus TypeScript/build/lint. This live result does not replace those receipts and does not establish product behavior for scenarios that never started.
