# 11: Hotkeys are read from settings.json

**What to build:** The bindings table stops being a constant. `settings.json` holds the hotkeys: the switch and send families each store a modifier set (the digits 1–9 stay), and each single binding (new workspace, build mode, show all, back, cycle) stores a full key combination. Missing values fall back to today's defaults, so behaviour is unchanged until someone edits them.

**Blocked by:** 06, 07, 08

**Status:** ready-for-agent

**Notes:**

- Esc while building stays fixed; it is not a user hotkey.
- Validation is pure and tested: a combination used by two bindings, or a family modifier that collides with another family or a single, is invalid; an invalid set falls back to the defaults as a whole and logs why.
- The hotkey layer maps key characters to US key codes for a fixed list of keys; widen it to the letters, digits and the keys a recorder can produce, or store key codes directly. Pick one and say why.
- The status menu shows each binding's shortcut text; it must read the current bindings, not constants.
- Re-registering when the bindings change is Issue 14's job; here they are read at launch.

- [ ] Test first (SW-20): default bindings equal today's table; decoding custom families and singles; invalid sets fall back to defaults.
- [ ] The status menu's shortcut texts follow the bindings.
- [ ] The typecheck check and the full suite pass.
