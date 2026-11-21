# 21: The first name prompt after launch selects its name

**What to build:** The first name prompt koko shows after it launches has its pre-filled name unselected, so typing appends to it ("Workspace 1SmokeT"); every later prompt selects it. Seen on the real Mac 2026-11-21 for New workspace (two relaunches out of two, and the first `scripts/smoke.sh prompts` after an install) and once for Save as template… right after a relaunch. Make the first prompt select its pre-filled name like the others.

**Files:** Sources/KokoSpaces/, scripts/smoke/

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- The panel is made on first use (`NamePromptController.makePanel`, `defer: true`) and `NamePromptView` sets `isNameFocused` on appear, which selects the whole name only when the field becomes first responder in a key window. On the first show the field already reports focused but no selection, so the focus most likely lands before the new panel is key. Discovery confirms the cause before choosing the fix (for example, focusing after the panel is key, or making the panel once at launch).
- Not unit-testable in SwiftUI here: the proof is the smoke check after a relaunch.
- Multiple displays: the prompt sits on the first screen; not involved.

- [ ] `scripts/smoke.sh prompts` relaunches koko before its first check (or a new smoke step does), so the first prompt after launch is the one checked.
- [ ] Manual check after install: after relaunching koko, the first New workspace prompt and the first Save as template… prompt show their pre-filled name selected, and typing replaces it.
- [ ] The typecheck check and the full suite pass.

## Comments
