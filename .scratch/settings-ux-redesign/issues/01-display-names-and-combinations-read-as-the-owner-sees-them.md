# 01: Display names and combinations read as the owner sees them

**What to build:** One place in the core that turns a slot and a combination into what the screen shows: a slot as its name with `built-in` written `Built-in`, and a combination as its displays joined by ` + ` in reading order (`Alienware + Built-in`). The status menu, the Settings window and the HUD use it wherever they now print a raw slot or a comma-joined combination. The HUD line `combinação nova, sem arranjo salvo` becomes English, naming the combination: `Alienware + Built-in: no saved arrangement`.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- The glossary, `koko state`, `koko arrangement` and every other CLI output keep slots and combinations as they are. This is screen text only.
- An unclassified display keeps the name macOS gives it. A display macOS has not named yet reads `Unnamed display`, never its display key, since no screen text shows a UUID (the spec's "UUIDs leave the rows"). The same goes for a stored combination part that is an unclassified display's key.
- Reading order is `WorkspaceState.displaysInReadingOrder`. A stored combination of a display that is not connected has no frame, so it is ordered as stored (sorted).
- The HUD line is `WorkspaceState.noSavedArrangementLine`. Update `docs/spec/displays.md` where it quotes it.
- Later Issues (05, 06, 07) use this for every new text; this Issue changes only the texts that exist now.

- [ ] Test first: `built-in` reads `Built-in`, `Alienware` stays `Alienware`, and the combination `Alienware,built-in` with the AW2724HF as main reads `Alienware + Built-in`.
- [ ] Test first: a connected display macOS has not named reads `Unnamed display`, and so does a stored combination part that is an unclassified display's key; a duplicate-rule slot such as `Alienware#0` reads as written.
- [ ] Test first: the status menu's profile row and the Settings window's saved arrangement rows use the new texts.
- [ ] Test first: a display change to a combination with no saved arrangement announces `Alienware + Built-in: no saved arrangement`.
- [ ] `docs/spec/displays.md` and `docs/spec/menu-bar-and-login.md` updated.
- [ ] The typecheck check and the full suite pass.

## Comments
