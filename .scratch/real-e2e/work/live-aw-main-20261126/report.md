# AW-main live validation: 2026-11-26

The owner explicitly said “pode rodar” after the AW-main expansion. A first preflight refused with only 36 seconds of HID idle; no pending folder or owner-state change occurred. After waiting, the run started on the unchanged AW-main layout.

Command: `cd e2e && E2E_LIVE=1 bun run e2e --issue .scratch/real-e2e/issues/44-run-the-daily-scenarios-with-aw-main.md`.
Harness revision: `f30f9795`. Installed app: `0.1.940-2820375`, ready and trusted; app sources were unchanged relative to that installation. Run `20261126-223342-f30f979`, 420.457 seconds, exit 1. Overall FAIL, no abort. Counts: 0 PASS / 10 FAIL / 1 CHECK / 0 SKIP / 0 INFO. Only the eleven implemented scenarios were selected; six missing catalogue scenarios remain unimplemented and are not silently validated by the zero SKIP count here.

Report: `~/Library/Application Support/koko-spaces-e2e/runs/20261126-223342-f30f979/report.md`, sibling `report.json`. Console: `/tmp/koko-live-aw-main.log`.

## Results

Build-01's identity, geometry, main-first numbering, initial membership, no unintended move, label and seed checks all passed. `build01.c11 seed-kept` is PASS and fulfils Issue 43's exact remaining live criterion. Its overall CHECK is the previously documented inability to read Delete Workspace enabled state (Issue 08). The AW-primary layout was not rearranged: the process log contains no displayplacer mutation.

Day-01 renamed the physical MacBook workspace as number 2 and created Dev on the AW. Its step 5 failed at `kh windows focus 435404 --cap-ms 2000`: exit 1 in 2,096 ms, not a subprocess timeout. The new suite-owned VS Code process was pid 17741, started at 22:34:19; the window was registered as cg 435404 with that PID/start identity. The exact native `focused` detail is absent from the narrative error, so the underlying AX/CG cause remains unclassified. The adjacent Koko events contain activations/observations without enough target information to prove the cause. This differs from Issue 34's successful native focus followed by wrong focusedDisplay, and from Issue 35's later key refusal.

The nine subsequent scenario starts failed with `0 new Visual Studio Code windows titled vscode-koko-e2e-dev, not one`. They did not execute their intended story. The guarded new-window driver compares IDs before and after opening the named run folder; repeated opens produced no qualifying new candidate. Whether VS Code reused a surviving window or another acquisition condition caused this remains to be established. The driver correctly did not guess or close a candidate. The focus/acquisition sequence is recorded in Issue 45 for triage, not declared a Koko product bug.

The rename-prompt UI path was also CHECK because the recorded P06 fact uses the CLI fallback. No assertions were weakened, no runtime source was changed during this run, and no live rerun was started after cleanup.

## Recovery

All 9 recovery stages are complete: input release; suite app cleanup; verified files; independently verified defaults; Koko readiness; owner-window re-homing; caffeinate; temporary directory; retirement (the stage list includes the actual applicable steps). Every leftovers list is empty, with no banner and no pending directory. The app cleanup recorded one suite app quit and two already gone, including the suite-owned VS Code process. Post-run Koko ping was ready and trusted. The owner was told the PC was available again before read-only triage.

Retired evidence: `~/Library/Application Support/koko-spaces-e2e/done/20261126-223342-f30f979/`. Original report and both failed/live histories are retained. Issue 44 remains ready-for-human because the daily stories did not finish; the earlier audit-hardening product sign-offs also remain pending. Issue 43 alone is eligible for closure on its PASS checkpoint.
