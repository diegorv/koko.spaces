# 01: Save a workspace as a template with its apps, and apply it

**What to build:** "Save as template" saves the active workspace under a name (D1): per display configuration, the main display's zone layout and, for each zone, the app of its members (bundle id, and a title when MVP 02's fingerprint has one). Zones are keyed by ordinal, because zone ids are minted fresh on every copy (`ZoneLayout(copying:)`). User templates appear in the build-mode picker after the built-in ones and live in a settings file of their own (SW-34, SW-35), which this Issue creates.

Choosing a template with apps makes the active workspace that template (roadmap decision 4b):

- The zone layout is copied, as with built-in templates (UX-8). Members the template does not hold leave the workspace.
- A listed app's window already open in this workspace goes into its zone through mvp-02-apps-come-back #05's place event. The matcher never sees a window that is already tracked, so it cannot do this.
- A listed app with no open window becomes a missing member in its zone and follows the workspace's closed-app policy: offered in the HUD under show, launched under reopen (roadmap decision 1).
- A listed app whose window is a member of another workspace: the window stays there, its zone stays empty, and koko reports the app (roadmap decision 3-interim).
- On a display configuration the template has no entry for, the main display's entry is used (roadmap decision 4a).

Main display only. The spec's Open questions (which configurations Save records, whether the picker asks before replacing, forget policy, where leaving members go, the form of the report, which entry is the main display's) are answered at triage, before this Issue leaves needs-triage.

**Blocked by:** none
**Also needs (other feature):** mvp-02-apps-come-back released, in particular #01 (missing members), #04 (the launch planner and the offer effect), #10 (placing the launched window), #11 (the Engine launch), #12 (the HUD with Open) and #05 (the place event)

**Status:** needs-triage

- [ ] Codec tests for the settings file: a round trip, its own `schemaVersion`, and an undecodable file kept aside as `.bad`.
- [ ] A reducer test: saving a workspace records the main display's zone layout and each zone's app by ordinal, for the display configurations chosen at triage.
- [ ] Build-mode panel model tests: user templates appear after the built-in ones.
- [ ] A reducer test: choosing a template with apps places an open window of a listed app in this workspace in its zone, creates a missing member for a listed app with no open window, and removes from this workspace the members the template does not hold.
- [ ] Reducer tests: a listed app with no open window gives the HUD effect under show and a launch effect with a claim under reopen.
- [ ] A reducer test: a listed app whose window is a member of another workspace leaves that window where it is and its zone empty, and returns the report.
- [ ] A reducer test: on a display configuration the template has no entry for, the main display's entry is used.
- [ ] The typecheck check and the full suite pass.

## Comments
