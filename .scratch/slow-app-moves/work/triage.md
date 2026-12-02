# Triage of Issue 01, 2026-12-02

Issue: [`../issues/01-a-park-or-restore-the-app-does-not-answer.md`](../issues/01-a-park-or-restore-the-app-does-not-answer.md). Status after this triage: `ready-for-agent` (see Decision).

## Files

- [`evidence/findings.md`](evidence/findings.md): the runs, with times and log lines, and what Unity was doing at 16:53–16:54.
- [`evidence/options-brief.md`](evidence/options-brief.md): the neutral brief the four option agents got.
- [`evidence/option-a.md`](evidence/option-a.md), [`option-b.md`](evidence/option-b.md), [`option-c.md`](evidence/option-c.md), [`option-d.md`](evidence/option-d.md): one report per agent, unedited (in Portuguese).
- [`repros/`](repros/): `repro.sh` and the two probes it runs (`frames.swift`, `axprobe.swift`).
- Raw captures, local and git-ignored: `tmp/unity-park-timeout-2026-12-02/triage-runs/run*/`.

## Answers to "To find out at triage"

1. **What the owner saw:** Herdr on the left half of workspace 2, Unity over GitHub Desktop on the right half of the 50/50 layout. run2 reproduced it, and the owner confirmed it was what they saw at 16:53.
2. **Whether it fixed itself:** no.
   - After a failed park, the window stays visible until a scan runs once the app answers again. A scan starts only from a mouse-up, an app activation, an AX notification or a change of window ids. In run2 Unity sat over workspace 2 for about 2 minutes, until the owner's mouse-up.
   - After a failed restore, the workspace stays empty and the focus fails too (run3). Pressing the hotkey of the workspace already shown does nothing (`effects 0`, run4). Switching away and back brings the window.
3. **What Unity was doing:** script compiles and domain reloads inside synchronous asset refreshes of 13.7 s and 18.2 s, started by changed scripts and asmdef files (Editor.log lines 5643–6369). A real domain reload kept Unity from answering AX for 4.39 s and 5.39 s (run5, run4).
4. **Reproduction:** `repros/repro.sh` keeps Unity's main thread busy through the Unity Pipeline CLI and switches as soon as Unity stops answering AX. Every failed park reproduced (run2 with an 8 s sleep, run4 and run5 with a real domain reload), and so did the failed restore (run3). `unity command script recompile` does not work as a trigger: with no code change it answers `up_to_date`.
5. **The fix:** four options, each evaluated by a fresh agent from the same brief. See the decision below.

## The four evaluations in one line each

This summary is the triage session's. The reports are the source.

| Option | Agent's verdict | Covers | Leaves open |
| --- | --- | --- | --- |
| A: longer AX timeout for park and restore | Not as the only fix; a cheap stopgap at about 10 s | Park, restore and focus (by lane order) for stalls up to the timeout | Stalls longer than the timeout. While a move is stuck, every scan waits its full 3 s. No automated test can go red |
| B: retry a failed park or restore once the app answers | Do it, narrow form | Park, restore and focus (by lane order) up to a 30 s give-up | Stalls over 30 s, an app that never answers. Inverts a `tested` rule and changes existing tests |
| C: scan after a failed park | Not alone | Park only, in its polling variant. A single scan right after the failure already happens today and does nothing | Restore, focus, the run4 hotkey case |
| D: change nothing (wontfix) | Not as the final answer | Nothing. Spec text still needs the measured facts | Everything above. Estimated several times per hour of Unity work with agents editing scripts |

## Comment from the triage session (not independent)

- No agent defended its own option as the only fix, except B's. A's agent says A becomes redundant once B exists, and C's agent says the same of C.
- B is smaller than the triage session first estimated: B's agent puts it in `EffectDispatcher` only, at about 50–70 lines, with no new probe, since the retried call itself is the probe.
- B needs the owner's approval to invert the `tested` spec rule "A failed move is logged and not retried" and to change `EngineDispatchTests.swift:705`, `:723`, `:744` and `RandomEngineRun.swift:924`.
- Nobody checked whether AX stays blocked through the 13–18 s refreshes, where the keyboard goes after a failed focus, or anything with two displays.
- No E2E catalogue scenario hangs an app, so the Issue's check points at `docs/manual-checks.md`, with `repros/repro.sh` as the script.
- The triage session's pick, after reading the reports, is B in its narrow form. Before the reports it had leaned to A, and three points in the reports moved it:
  - with A, every scan waits its full 3 s while a move is stuck, so healthy apps are observed late during each compile;
  - no automated test can go red on A, while B has a red test with the existing fakes;
  - B also covers stalls up to 30 s, and in 6 → 2 → 6 the newer restore replaces the pending park instead of the window flickering.

## Is B the best in the long term? (triage session's view, not independent)

Of the four options, yes. B is still not the general answer, and the owner has already turned that answer down once.

**The general answer** would be a desired-state reconciler: koko keeps comparing where each window should be with where it is, and corrects any difference once the app answers. One mechanism would cover failed parks, failed restores and apps that ignore a move. The owner kept it out of scope in MVP 01 hardening: "A general desired-state or frame reconciler, and any automatic repair of a window left at its park point (E3: report only)" (`.scratch/archived/mvp-01-hardening/spec.md:37`, and `docs/spec/parking-and-rescue.md:160`). Reopening it is an architecture decision, for a fresh agent to evaluate, not this session.

**Why B ages well:**
- The spec left it as a deferred follow-up. "A failed move is retried" is not built, and MVP 02 Issue 03 left the follow-up "until the log shows which effect fails" (`docs/spec/parking-and-rescue.md:162`). The log now shows it: parks and restores with `-25204`.
- It stays in `EffectDispatcher`, with no change to the core. A later reconciler could remove it (about 50–70 lines) without undoing anything else.
- A test can go red on it with the existing fakes.

**Where B ages badly:**
- It replays a decision made earlier. That is safe today because a newer effect for the same window replaces the pending one. Each later feature that moves windows outside that rule is a new source of late, wrong moves.
- It gives up after 30 s, and then the state and the screen diverge again, as today.
- It covers timeouts only. An app that refuses or undoes a move (the spec cites failed restores of Calculator) still diverges.
- Retrying a failed restore is, as the owner sees it, koko repairing a window left at its park point, which E3 chose to report only. B is far narrower (a timeout only, the effect in flight only, up to 30 s), but approving it relaxes E3 a little.

## Decision

**Option B, chosen by the owner on 2026-12-02,** in the narrow form of its report. The Issue now carries the "What to build" and the acceptance criteria, and its status is `ready-for-agent`. The owner approved inverting the `tested` spec rule and changing the tests listed above, which came with the B on the table:
- retry only failures with `-25204` (`cannotComplete`), with a 1 s pause between attempts;
- give up 30 s after the first failure;
- no focus retry of its own: the focus waits in the app's lane and runs once, after the restore;
- invert the spec rule and change the tests listed above.

## Open for the implementer

Nobody checked these during triage:

1. **Which AXError a pid that has quit returns.** If it is `-25204`, a move of a window whose app quit would be retried for 30 s for nothing. That is why the Issue asks for a retry to stop once no running app has that pid.
2. **Whether AX stays blocked through a 13–18 s asset refresh.** The 4.39 s and 5.39 s stalls were measured on real domain reloads (run4, run5). The 13.7 s and 18.2 s refreshes come from the Editor.log of the incident, and two switches during them succeeded (16:54:09 and 16:54:10). So AX may answer between parts of a refresh.
3. **The 1 s pause and the 30 s limit.** Both come from the option B report (`evidence/option-b.md`) and were not measured. 30 s covers every stall seen so far, but no repro ran against a long refresh. The manual check is where to see whether 30 s holds.
