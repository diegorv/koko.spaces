# The brief the four option agents got

Four fresh agents (model Fable, general-purpose, no conversation context), one per option, got this same text. Only the line "Your option: …" differed, and the D brief asked in item 1 for the documents D would change and in item 2 for what the owner lives with, plus a frequency estimate. Their reports, unedited, are `option-a.md` to `option-d.md`. The brief pointed at `tmp/unity-park-timeout-2026-12-02/triage-runs/FINDINGS.md`, which is copied here as `findings.md`.

---

You are evaluating ONE design option for a bug in koko spaces, a macOS window manager written in Swift. Repo: /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github. Four agents each get one of four options; yours is **Option X**. Give a hard, evidence-based evaluation, not advocacy: if your option is a bad idea, say so.

## Hard limits
- Read-only. Do not edit, create or delete any file. Do not run `koko` commands other than `koko --help`, do not run `unity` commands, do not run the e2e suite, do not move windows. The owner is using the Mac right now.
- Keep searches inside the repo (skip `.build`, `node_modules`, `.git`). The only outside file you may read is `/Users/diegorv/Dev/hobbies/games/Emberwake/Logs/Editor.log`, and only if you need it.
- Do not spawn subagents.
- Verify every claim about the code by reading it, and cite `file:line`. Say plainly what you could not verify.

## The problem (neutral)
koko hides the windows of a hidden workspace by moving them to a "park point" at a display corner (a park) and brings them back with a restore, both through the Accessibility (AX) API. Every AX call carries a 1 s messaging timeout (`Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:16`). When an app's main thread is busy (Unity during a script compile, a domain reload or a synchronous asset refresh), the park or restore fails with AXError -25204 (cannot complete), and koko logs `effect not carried out: …` while its state already holds the window as parked (or shown).

Observed on the owner's Mac (single display), reproduced in triage:
- A failed park leaves Unity visible over another workspace (over the right half of a 50/50 layout) while koko holds it as parked. It stayed there for about 2 minutes, until a mouse-up triggered a scan, which re-parked it as "escaped".
- A failed restore leaves the workspace empty (Unity stays at its park point while koko holds it as shown). The focus effect also failed. Pressing the hotkey of the workspace already shown does nothing (`effects 0`); switching away and back fixes it.
- A real Unity domain reload kept Unity from answering AX for 4.4 s and 5.4 s. In the original incident Unity also ran synchronous asset refreshes of 13.7 s and 18.2 s; two switches in that window succeeded, so whether AX was blocked throughout is unknown.

Read these first:
- The Issue: `.scratch/slow-app-moves/issues/01-a-park-or-restore-the-app-does-not-answer.md`
- Triage facts and raw captures: `tmp/unity-park-timeout-2026-12-02/triage-runs/FINDINGS.md` and the `run*/` folders next to it.
- The spec: `docs/spec/parking-and-rescue.md` ("What you see when a park fails", "An app that does not answer keeps its windows as they are", "A restored window still at its park point stays in its workspace", "What you see when a restore fails", Open points).
- A related open Issue: `.scratch/bug-audit-2026-12-02/issues/01-coalesce-window-scans.md`.
- `GLOSSARY.md` and `docs/adr/` for terms and past decisions.
- Code entry points: `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift`, `AccessibilityWorker+Windows.swift`, `AccessibilityElement.swift`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift`, `Sources/KokoPlatform/Engine/Engine+Observing.swift`, `Sources/KokoPlatform/WindowSystem/`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`, and the tests under `Tests/`.

## The four options (for context; evaluate only yours)
- A: a longer AX messaging timeout for moves (park and restore) than for reads.
- B: retry a failed park or restore once the app answers again.
- C: schedule a scan after a failed park, so the existing escaped re-park path parks the window again.
- D: change nothing; close the Issue as working as specified (wontfix).

## Your option: X — …

## Deliver (in Brazilian Portuguese; code identifiers, paths and log lines stay as they are; at most about 800 words)
1. **What would change:** the files and functions (`file:line`), and a rough size. If the option has variants that matter (a value to pick, a scope to pick), name them and say which you would pick and why.
2. **What it fixes and what it does not**, case by case: failed park (run2), failed restore (run3), pressing the shown workspace's hotkey after a failed restore (run4), failed focus (run3), a stall longer than any bound the option uses (the 13–18 s refreshes), an app that never answers again, and the owner switching 6 → 2 → 6 during one stall.
3. **Risks and new failure modes**, including how it interacts with the one-thread-per-app worker, the per-app effect lanes in `EffectDispatcher`, scans and their 3 s deadline, the scan cancellation of the related Issue, the escaped re-park cap, relaunch, and multiple displays (untested on hardware; say what you can tell from code only).
4. **Testability:** the seam a test would use, whether existing fakes support it, and whether a test there could go red on this bug or would only pass trivially.
5. **Spec and doc changes** it would need.
6. **Verdict:** do it or not, against the other three options and against changing nothing. State the strongest argument against your own option.
