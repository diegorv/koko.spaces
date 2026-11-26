# 33: day-01 moves windows across displays by AX, which koko now puts back

**What to build:** Kind: drift. Found by live run 2, run 3 (Issue 09): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-000652-071547f/report.md`, git 071547f, verdict FAIL. Day-01 step 5 failed with "VS Code did not join Dev after it was moved onto the AW", and steps 6–24 were skipped.

What happened:
- VS Code (`code -n`, `logs/harness.ndjson` line 337) opened on the MacBook. So step 5 took its "a stand-in for where macOS put it: a crossing, so it joins Dev free" branch.
- It ran `moveOnto`, an AX `kh windows set-frame 430308 350.5 -965.5 735 869` (line 356, 03:07:31.424Z).
- Then it waited 3 s for VS Code to join workspace 3. koko observed the move (`#36 observed … effects 2`, 00:07:31.588 local) and announced on the MacBook (00:07:31.615): it put the window back.

That is koko's spec today. `docs/spec/displays.md`: "Only your own drag moves a window to another display's workspace (owner decision 1 of `.scratch/crossings-and-rules/spec.md`, 2026-11-25, amending ADR-0010)". And: "A shown window seen centred on another display with no koko drag of it … was moved by another app or macOS … It is put back … with a HUD line "<app> moved back to <display>"". Issue 08's scenarios were written before that decision, so koko behaves as built and the scenario's expectation is stale.

Change (test first, fake koko): every `moveOnto` in `e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts` (lines 434, 826 and 937) brings the window to the other display's workspace the way the spec allows. Either a real koko drag with `kh mouse drag` (title-bar grab from P07, dropped with ⇧ so it lands free), or `koko send <ws> --window <id>`. Prefer the CLI where the step's story is not "I drag it", and say which in each step's `why`. Remove `moveOnto` if nothing uses it. Each changed step keeps its checkpoint; only its driver changes. Add a check, or a note on the step, that an AX move alone is put back, citing displays.md, if that is cheap.

Then Issue 09 runs again.

**Files:** e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts, e2e/scenarios/fixtures.ts, e2e/src/scenarios-test/fixtures.test.ts, e2e/src/scenarios-test/fakes.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
