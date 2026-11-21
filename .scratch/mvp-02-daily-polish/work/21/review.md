VERDICT: APPROVED

## Acceptance criteria

- [met] `scripts/smoke.sh prompts` relaunches koko before its first check (or a new smoke step does), so the first prompt after launch is the one checked. — `scripts/smoke/prompts.py:9` calls `kk.relaunch()` as its first check, before any key is sent; the next prompt opened is New workspace (`:14-20`), which checks `selected == value` and that typing replaces it. That is the check that caught the bug on the first run after an install. `kk.relaunch()` (`scripts/smoke/kk.py:76-87`) quits by bundle id, waits until the process is gone, opens `~/Applications/koko.spaces.app` (the target in `scripts/install.sh:14-15`), and waits until it runs. Its docstring says quit unparks every window and the next launch parks them again. The code agrees: `Engine+Termination.swift:15-25` runs `quit()`, which restores every parked window and sets the clean-shutdown flag (`WorkspaceState+Relaunch.swift:136-145`). Run here: `ast.parse` of both files passes, `sh -n scripts/smoke.sh` exits 0, the installed app path exists, and `application id "dev.diegorv.koko-spaces" is running` returns `true`. The check has not been run end to end on the desk.
- [not met] Manual check after install: after relaunching koko, the first New workspace prompt and the first Save as template… prompt show their pre-filled name selected, and typing replaces it. — Not done. It needs the installed app on the real Mac, so the owner has to run it. The code path supports it. `NamePromptController.makePanel(for:)` (`NamePromptController.swift:78-89`) is only called for the first prompt that is shown, and it passes that prompt's `model.text`. `NamePromptView.init(engine:name:)` (`NamePromptView.swift:22-25`) puts that text in `@State name` before the field exists. This covers New workspace and Save as template… equally, because the code does not depend on the prompt kind. The cause rests on a standalone experiment (discovery), not on koko itself. See finding 1.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0 (both run here on HEAD 76fa4c2). `scripts/test-file.sh Tests/KokoCoreTests/NamePromptModelTests.swift` exit 0, 8 of 8 passed (run here). The changed files are in the `KokoSpaces` app target, which has no test target. The full suite is deliver's to run.

## Test verdict

My test verdict rests on `Tests/KokoCoreTests/NamePromptModelTests.swift`. It covers the `NamePromptModel.text` that the panel now takes at creation. The branch adds or changes no test file. The changed app code (`NamePromptView`, `NamePromptController`) has no unit tests. The Issue Notes accept that, because SwiftUI focus cannot be driven here, so the smoke check is the proof. No test asserts a name, message or path that the branch changes: I searched `Tests/` for `NamePromptView`, `makePanel` and the panel titles.

## Correctness

- First prompt: `show` → `makePanel(for: model)` → `setContentSize(fittingSize)` builds the hosted view, with the field already holding `model.text` → `makeKeyAndOrderFront`. If AppKit then makes the field first responder on its own, the field already holds the whole name, and taking focus selects all of it. The `.task(id: model)` then writes back the same value and sets focus that is already on, so it changes nothing.
- Later prompts: the panel is reused (`self.panel ?? …`), the initial `@State` value is not read again, and `.task(id: model)` sets the name and focus as before. On this path the branch changes nothing.
- No other caller builds `NamePromptView` (only `NamePromptController.swift:88`), so the new required `name:` parameter breaks no other code.
- The evidence line refs that moved in `docs/spec/workspaces.md` and `docs/spec/build-mode-and-templates.md` point at the right lines: `:41` is the 280 pt width, `:46` the captions, `:52-53` the Cancel/Esc button, `:95-111` confirm and cancel, `:36-76` content plus refusal, `:60-65` the `.task`. No other spec doc refers to `NamePromptView.swift` lines.

## Scope

All within scope. `Sources/KokoSpaces/` and `scripts/smoke/` are the Issue's Files. `scripts/smoke.sh` changes only its usage line, which describes the changed check. The spec docs changes are the project's evidence-ref upkeep plus the behavior the fix makes true.

## Findings

1. **minor** — `Sources/KokoSpaces/NamePromptView.swift:18-25`: the cause was confirmed in a standalone panel, not in koko. The build report infers that koko's `.task` runs after the panel shows, from the symptom. The fix works in both orders in that experiment, so the inference matters less, but nothing has run in koko yet. Fix: before the Issue is resolved, the owner runs `scripts/smoke.sh prompts` after install and does the manual Save as template… check after a relaunch. If either still shows the name unselected, reopen discovery. Do not add a second fix on top.
2. **nit** — `docs/spec/workspaces.md:37`: the evidence range `NamePromptView.swift:17-102` starts on a blank line. Fix: `NamePromptView.swift:18-102`.
3. **nit** — `docs/spec/workspaces.md:33,35`: the behavior is still tagged `hand-checked`, but the text now says the name is "selected … so typing replaces it", and no hand check has confirmed that yet. Release gate item 3 checked only that the prompt appears. The open point at `:209` does say the run after install is open, so readers are not misled. Fix (optional): leave as is until the owner's run, then drop the open point's last sentence.
4. **nit** — `scripts/smoke/kk.py:86`: `relaunch()` waits a fixed 3 s for koko to re-match and re-park setup's windows. The checks that need Finder parked in workspace 2 run much later, so a slow re-match is unlikely to matter. If the owner's run flakes there, wait on the snapshot instead (Finder listed in workspace 2). No change needed now.

## Resolution

- Finding 1 (minor): accepted, no code change. It is an owner action: run `scripts/smoke.sh prompts` after install and the manual Save as template... check after a relaunch; the Issue's manual criterion stays unticked until then. If either shows the name unselected, reopen discovery.
- Finding 2 (nit): fixed. `docs/spec/workspaces.md:37` now cites `NamePromptView.swift:18-102`; the open point at `:209` had the same blank-line start (`:17-25`) and now cites `:18-25`.
- Finding 3 (nit): left as is, as the finding allows, until the owner's run; then drop the open point's last sentence.
- Finding 4 (nit): no change, as the finding says.
