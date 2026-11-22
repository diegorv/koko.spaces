# 04: A preset seats each app in its zone

**What to build:** Seating apps in zones is done by dragging each window by its title bar onto a zone. On 2026-11-22 the scenario could not grab a maximized Chrome window or KokoBrain by any of six title-bar points, and every app had to be placed by hand on every day's setup. The owner's aeroespace-space tool keeps, per workspace, a preset that names which app goes in which place and at what size, gathers those apps from other workspaces and re-applies as windows open. koko's templates hold zones only, no apps (`docs/spec/build-mode-and-templates.md`, "Saving the zones as your own template").

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Sources/KokoSpaces/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** 01

**Status:** needs-triage

**Notes:**

- Likely shape: a workspace's layout can name, per zone, one or more apps (bundle ids, in stack order). Applying it (from build mode, a hotkey, or when a window of a named app opens or joins the workspace) moves each named app's window into its zone; windows no zone names stay free.
- Ideas from aeroespace-space (`docs/presets-file.md`, `test/apply.test.ts`, `test/daemon.test.ts` there): a zone can hold a stack (its accordion); `which` oldest/newest and a `title` regex pick among an app's windows; "gather" brings a named app's window from another workspace; `others` decides what happens to unnamed windows (keep, minimize, send to a workspace); a preset per display; re-applying is idempotent.
- Related: Issue 01 (variants), Issue 03 (app rules: a rule could name a zone too).
- Open questions for the owner:
  1. Does a preset live with the workspace (its layout names apps) or in a template you can apply anywhere?
  2. Apply automatically when a named app's window opens, or only on demand?
  3. Gather from other workspaces, and from the other display's shown workspace too?
  4. A keyboard way to put the focused window in zone N (no preset), for apps that are hard to drag?
- Multiple displays: a preset per display configuration, like the zone layout.

- [ ] The owner answers the open questions (recorded in Comments), then the Issue is set to ready-for-agent with test-first criteria.

## Comments

- 2026-11-22, owner's answers (survey):
  1. The preset lives in the workspace's variant (Issue 01): a variant names which apps go in which zone.
  2. It applies whenever a window of a named app opens or joins the workspace, and on a variant change all its apps rearrange (aeroespace-space's daemon).
  3. Gather: only from hidden workspaces, never from a workspace shown on the other display.
  4. Windows no zone names stay free ("keep").
  5. A hotkey that puts the focused window in zone N, without a preset, is its own Issue: 06.
  Blocked by 01 (variants).

- 2026-11-22: every question is answered (see above). Next step, test-first criteria and ready-for-agent, after Issue 01 lands.
