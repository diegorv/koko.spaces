# 21: The first name prompt after launch selects its name

**What to build:** The first name prompt koko shows after it launches has its pre-filled name unselected, so typing appends to it ("Workspace 1SmokeT"); every later prompt selects it. Seen on the real Mac 2026-11-21 for New workspace (two relaunches out of two, and the first `scripts/smoke.sh prompts` after an install) and once for Save as template… right after a relaunch. Make the first prompt select its pre-filled name like the others.

**Files:** Sources/KokoSpaces/, scripts/smoke/

**Blocked by:** none

**Status:** resolved

**Notes:**

- The panel is made on first use (`NamePromptController.makePanel`, `defer: true`) and `NamePromptView` sets `isNameFocused` on appear, which selects the whole name only when the field becomes first responder in a key window. On the first show the field already reports focused but no selection, so the focus most likely lands before the new panel is key. Discovery confirms the cause before choosing the fix (for example, focusing after the panel is key, or making the panel once at launch).
- Not unit-testable in SwiftUI here: the proof is the smoke check after a relaunch.
- Multiple displays: the prompt sits on the first screen; not involved.

- [x] `scripts/smoke.sh prompts` relaunches koko before its first check (or a new smoke step does), so the first prompt after launch is the one checked.
- [x] Manual check after install: after relaunching koko, the first New workspace prompt and the first Save as template… prompt show their pre-filled name selected, and typing replaces it.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/21-the-first-name-prompt-after-launch-selects-its-name`: the name prompt now selects its pre-filled name on the first show after launch (`NamePromptView` focus timing); `scripts/smoke.sh prompts` relaunches koko before its first check; `docs/spec/workspaces.md` describes the behavior and its evidence ranges. Review round 1 APPROVED (fix round: evidence ranges moved to code lines `NamePromptView.swift:18-102` and `:18-25`; findings 1, 3, 4 need no code change), round 2 APPROVED. Tests: typecheck and lint exit 0; full suite on d439c63 exit 0, 0 failures. Open: the manual check after install needs the owner on the real Mac.
- 2026-11-21, smoke on the real Mac with main at f792ae6 installed: `scripts/smoke.sh prompts` (which now relaunches koko first) passed whole, the first New workspace prompt showing "Workspace 4" selected; after another relaunch the first Save as template… prompt showed "Workspace 1" selected.
