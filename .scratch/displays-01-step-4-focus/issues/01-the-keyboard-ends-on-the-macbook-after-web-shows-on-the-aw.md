# 01: After Web shows on the AW2724HF, the keyboard ends on the MacBook, so displays-01 stops at step 4

**What to build:** after `koko switch 4 --display <AW>` shows Web on the AW2724HF while the AW has the keyboard, the keyboard stays on the AW, so displays-01 step 4 ("Back to the code", ⌃⌥⌘B on the AW) runs, and the scenario goes on through step 23, which no run has reached yet.

displays-01 stopped at step 4 in three of three live runs on 2026-12-02 (koko 0.2.709-0354a05): `20261202-053024-828d12e`, `20261202-053334-828d12e` and `20261202-053759-3441c7a` (arrangement B). Each time step 3 passed (c3: the AW shows Web with Chrome-B full, the MacBook did not move), then `postKey` waited 2 s for `focusedDisplay` to be the AW and found the MacBook: `focus moved to 37D8832A-2D66-02CA-B9F7-8F30A301B230#0, not the AW`. koko's notice log shows the switch (`#491 switchToNumber 4 display <AW>`) followed within 400 ms by five `activated` events. Not known yet: which app and window those activations name (koko's log does not name them, not even at debug level: `#13 activated queued 1 effects 0`; agent-desktop's frontmost app and focused window, read after the switch, would), and whether Chrome, which has Chrome-A in Ai on the MacBook and Chrome-B in Web, raises Chrome-A when koko focuses Chrome-B. If it does, this is a koko bug (a switch that gives its display the keyboard loses it to another window of the same app); if the scenario's step 3 leaves the focus somewhere a person would not, it is the scenario's.

A named-display switch is unchanged by preferred-display-switch Issues 01 and 02. Before 2026-12-02 displays-01 never got past its start.

**Blocked by:** None (can start immediately)

**Status:** needs-triage

- [ ] A live run names the app and window of each activation after step 3's switch and says whether koko or the scenario moves the keyboard to the MacBook.
- [ ] Depending on that: a core or Engine test, written first and seen failing, for koko's fix; or the scenario's step 3 or 4 changed so the keyboard is where the owner left it.
- [ ] displays-01 runs past step 4 live.

E2E: displays-01

## Comments

- 2026-12-02: opened when the owner closed preferred-display-switch Issue 01 on the steps that cover its change (displays-01 steps 1-3, zones-01 47/0/1).
