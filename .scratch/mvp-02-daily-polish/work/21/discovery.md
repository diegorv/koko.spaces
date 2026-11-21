# Issue 21 discovery

## Cause (confirmed)

A standalone copy of the panel (same `NSPanel` style, level and behaviour, same view layout, `.task` focus, accessory app, not active) logged the field editor's string and selection. When the view's `.task` runs after `makeKeyAndOrderFront` (as it does in koko, since the bug shows there):

- first show: right after ordering, the field is already first responder with an empty string. AppKit picks the first key view the first time a window becomes key, before the task sets the name. The task then sets the name into the field being edited (caret at the end), and `isNameFocused = true` changes nothing because the field already has focus. Result: `Workspace 1`, nothing selected.
- later shows: the field is rebuilt (the content goes while the model is nil), the panel itself is first responder after ordering, and the task's focus selects all of the name already set.

Making the panel once at launch does not help (same result: AppKit's pick happens on the first key, whenever the panel was made). A `TextSelection` binding set in the task fixed the late case but emptied the field when the task ran before ordering. What works in both orders: the field exists with the name already in it, so AppKit's first pick (or the task's focus) selects all of it.

## Files that change

- `Sources/KokoSpaces/NamePromptView.swift:13-16`: an `init(engine:name:)` that starts `name` at the first prompt's text (`State(initialValue:)`), with a comment saying why; the `.task` (`:51-56`) stays for later prompts.
- `Sources/KokoSpaces/NamePromptController.swift:57-59,78-88`: `makePanel(for: model)` passes `model.text` to the view.
- `scripts/smoke/kk.py`: `relaunch()`: quit koko by bundle id (it unparks every window before it exits), wait until it is gone, `open -b`, wait until it runs, give it time to re-match and resume the desk.
- `scripts/smoke/prompts.py:1-12`: relaunch first and check it; the New workspace check is then the first prompt after launch.
- `scripts/smoke.sh:12`: the prompts line says it relaunches koko first.
- Docs: evidence line ranges for `NamePromptView.swift` in `docs/spec/workspaces.md:37,45` and `docs/spec/build-mode-and-templates.md:31,91,195` shift; `workspaces.md:35` says the name is selected.

## Plan

1. View + controller change → verify: typecheck (`swift build --build-tests && scripts/lint.sh`). No unit test: the app target has none and SwiftUI focus is not drivable here (Issue Notes); the proof is the standalone experiment above and the smoke check after install.
2. Smoke relaunch → verify: `python3 -m py_compile` on the changed scripts; `sh -n scripts/smoke.sh`. Not run against the desk (the owner runs smoke checks).
3. Docs evidence refs → verify: grep the new line numbers.

## Defaults taken

- Relaunch inside `prompts.py` (not a new smoke step), so `scripts/smoke.sh prompts` alone covers the first-prompt case.
- Relaunch waits a fixed 3 s after the process is back before the first check, like the other checks' sleeps.

## Risks

- The experiment is not koko: the exact moment the task runs in koko is inferred from the symptom (it matches the "task after ordering" case exactly). Both orders select with the fix in the experiment.
- Relaunching koko in the smoke check unparks and re-parks setup's windows; if re-match fails the later checks fail too, which the relaunch check reports first.
- Multiple displays: not involved (the prompt sits on the first screen).
