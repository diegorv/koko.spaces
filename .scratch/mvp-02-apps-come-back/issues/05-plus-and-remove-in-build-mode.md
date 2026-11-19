# 05: "+" to fill a zone and ✕ to remove, in build mode

**What to build:** in build mode each zone gets a "+" that lists apps (running and installed) and running windows. Picking an app launches it into that zone. Picking a running window places it there, moving it from its other workspace by default (UX-13). That pick is one reducer event naming the workspace, the window and the zone, so that the template-with-apps slice (`.scratch/mvp-02-templates-with-apps/`) and the CLI's place command reuse it instead of writing a copy of their own. Each member also gets an ✕ [OQ-9]: on a missing app it forgets the member; on a window whose only workspace is this one (always the case before MVP 04) it is disabled, with the hint "Send it with ⌃⌥⌘⇧n", so no window is ever stranded or made unmanaged.

**Blocked by:** 04

**Status:** needs-triage

- [ ] Reducer tests: picking a running window of another workspace for a zone moves its membership here with that zone as placement; picking an app returns a launch effect with a claim for that zone.
- [ ] Reducer tests: `memberRemoved` for a missing app forgets it, and for a window whose only workspace is this one changes nothing. The build-mode panel model shows that window's ✕ disabled with the hint "Send it with ⌃⌥⌘⇧n".
- [ ] The build-mode panel model lists running windows by app and title, and installed apps by name.
- [ ] The typecheck check and the full suite pass.

## Comments
