# Triage runs, 2026-12-02 (local time −03:00)

Facts from the triage of `.scratch/slow-app-moves/issues/01-a-park-or-restore-the-app-does-not-answer.md`. Raw captures stay local and git-ignored in `tmp/unity-park-timeout-2026-12-02/triage-runs/runN*/`: `marks.log` (what the script did, when), `ax.log` (an AX probe reading Unity's `AXWindows` every 100 ms with a 250 ms timeout; it prints only when answering flips), `frames.log` (Unity's layer-0 windows from `CGWindowListCopyWindowInfo` every 50 ms; it prints only on change), `stream.log` (`log stream --level debug` for subsystem `dev.diegorv.koko-spaces`). The scripts are in `../repros/`.

Setup: koko 0.3.9-b78e571 (pid 60015), one display (AW2724HF, visible frame 0,75 1920×939). Unity 6.6 (pid 27446), window key 306 (CG id 8959), the only window of workspace 6 (id 9), zone frame (0,75) 1920×939, park point (1919,986). Workspace 2 holds Herdr (left half) and GitHub Desktop (right half) in a 50/50 layout.

## Method

`../repros/repro.sh`: `koko switch <start>`, wait 2 s, make Unity's main thread busy through the Unity Pipeline CLI (`unity command script eval`), wait until the AX probe sees Unity not answering, then `koko switch <target>`, then record for N seconds.

- `BUSY=sleep`: `System.Threading.Thread.Sleep(8000)` on Unity's main thread.
- `BUSY=reload`: `UnityEditor.EditorUtility.RequestScriptReload()`, a real domain reload.
- `unity command script recompile` does not work as a trigger: with no code change it answers `status: up_to_date` and nothing reloads (run1).

## Runs

**run1** (aborted): the recompile answered `up_to_date`; Unity never stopped answering. The owner then switched by hand: Unity parked, restored and parked again normally (17:20:46–47).

**run2, park while Unity sleeps 8 s** (WS 6 → WS 2):
- 17:22:38.393 Unity stops answering AX (`-25204`).
- 17:22:38.430 `koko switch 2`.
- 17:22:40.237 `effect not carried out: park of window 306 (com.unity3d.UnityEditor5.x): AccessibilityError -25204`.
- 17:22:41.260, 17:22:43.395 `observed … effects 0`.
- 17:22:46.074 Unity answers again.
- Unity stays at (0,75), on screen over workspace 2 (over GitHub Desktop's half), while `koko state` reports it `parked` in WS 6. Still there at 17:23:39 (one-shot frame read).
- `run2-click/` (watcher started 17:23:54): Unity at (0,75) until 17:24:38.176 `pointer` (a mouse-up by the owner), 17:24:38.232 `observed … effects 0`, 17:24:39.449 `observed … effects 1`, 17:24:39.575 Unity at (1919,986). No koko event between 17:22:46 and 17:24:38.
- The owner confirmed this is what they saw at 16:53: Herdr on the left half of workspace 2, Unity over GitHub Desktop on the right half.

**run3, restore while Unity sleeps 8 s** (WS 2 → WS 6):
- 17:25:53.803 Unity stops answering; 17:25:53.886 `koko switch 6` (`effects 4`).
- 17:25:54.912 `effect not carried out: restore of window 306 … -25204`.
- 17:25:56.919 `effect not carried out: focus of window 306 … -25204`.
- 17:26:01.524 Unity answers again.
- Unity stays at (1919,986) while `koko state` reports WS 6 active and window 306 `shown`. No effect until the end of the run (17:26:24).

**run4, park during a real domain reload** (started from run3's end state):
- 17:26:25.176 `koko switch 6` while WS 6 was already active: `switchToOwnDisplay 9 … [D:9] -> [D:9] effects 0`. Unity stayed at its park point: switching to the workspace already shown did not restore the window whose restore had failed.
- 17:26:27.601 Unity stops answering (domain reload); 17:26:27.679 `koko switch 2`; 17:26:28.712 `park … -25204`; 17:26:32.990 Unity answers (5.39 s not answering). No visible effect, since Unity was already at its park point.

**run5, park during a real domain reload, clean start** (WS 2 → WS 6 → WS 2):
- 17:27:19.723 `koko switch 6` restores Unity to (0,75).
- 17:27:20.276–20.392 a 0.12 s not-answering blip. The script's wait matched that blip, so `koko switch 2` came at 17:27:21.853 (`effects 4` at 21.866), about 0.4 s before the domain reload made Unity stop answering at 17:27:22.255 (probe time).
- 17:27:22.902 `park … -25204`.
- 17:27:25.326 and 17:27:25.427 `pointer` events (the owner touched the mouse).
- 17:27:26.648 Unity answers (4.39 s not answering); 17:27:26.799 `observed … effects 1`; 17:27:26.860 Unity at (1919,986).

## What Unity was doing at 16:53–16:54 (the original report)

From `/Users/diegorv/Dev/hobbies/games/Emberwake/Logs/Editor.log` (Unity started 16:46:34; the log has few timestamps, the `NSEventModifierFlagFunction` lines printed during each domain reload carry one):
- Line 5650–5672: a forced synchronous recompile and domain reload (profiled 3002 ms) ending around 16:53:52.338 (line 5666).
- Then `[ScriptCompilation] Requested script compilation because: AssetDatabase observed changes in script compilation related files`, a compile that failed (line 6193, `Assets/Tests/EditMode/BuildRulesTests.cs` errors) and `Asset Pipeline Refresh … Total: 13.734 seconds - Initiated by RefreshV2(AllowForceSynchronousImport)` (line 6208).
- Then another compile and domain reload (line 6332–6347, profiled 6973 ms) around 16:54:27.800 (line 6341), inside `Asset Pipeline Refresh … Total: 18.152 seconds` (line 6369).
- The four failures of the report (16:53:57.965, 16:54:18.925, 16:54:32.788, 16:54:34.796) fall in this window. Two switches at 16:54:09 and 16:54:10 logged no failure.
