# 02: A new window fills its waiting zone

**What to build:** a new window whose app and exact title match a missing member takes that member's place: it becomes the member's window and goes to the member's placement, instead of staying where macOS put it ([spec](../spec.md) story 6 and the Implementation Decision "A new window fills a missing member only if it matches by document or title..."; UX-16). A member of the active workspace is restored to its placement; a member of a workspace that is not active is parked, so the workspace is whole when the user switches to it. Any other new window joins the active workspace as in MVP 01. A window koko already tracks never fills a missing member, whatever its title becomes: koko never rearranges what the user arranged (UX-16).

- **One pure matcher.** A pure function in KokoCore pairs the observation's newcomers with the missing members (members with no window, from Issue 01), one to one: same bundle id and the same non-empty title (`Fingerprint.title`). A nil or empty title never matches, on either side. Each window fills at most one member and each member takes at most one window. Within a workspace, the member with the lowest member id is filled first; across workspaces, see Q2. Newcomers are taken in observation order. Its inputs are the whole newcomer list and every missing member, not one window at a time: Issue 08 grows the fingerprint, Issue 09 turns this function into the scored one-to-one assignment, and Issue 10's claim takes a newcomer this matcher leaves unpaired (the full fill order is in Issue 10's Notes).
- **Filling.** The window is tracked as a newly joined window is today, but it is bound to the existing member: the member keeps its id and its placements in every configuration, `Member.window` is set, `Member.fingerprint` goes back to nil (`Member.swift:8`, "A snapshot kept only while the member is missing"), and no new member is minted.
  - **Active workspace:** `.restore(window:binding:frame:)` to the placement's frame in the current configuration (`frame(of:in:on:)`, `WorkspaceState+Switch.swift:148-156`): the zone frame for `.zone`, the stored frame for `.free`. The window's visibility becomes `.shown(frame:)` at that frame, as the snap does (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:69-70`).
  - **Another workspace:** `.park(window:binding:position:)` at `parkPosition(of:on:)` (`WorkspaceState+Switch.swift:140-143`), with visibility `.parked(lastShown:)` at the frame the window opened at, as `assertDesk` parks a shown window (`:129-131`). A later switch to that workspace restores it to its placement (`:124-128`). During show all it is not parked (invariant 5, `WorkspaceState+Invariants.swift:58-59`) and gets no effect; the next switch parks it.
- **Not moved.** A matched window that is left alone (app hidden or native fullscreen) is bound to the member with no effect, as `assertDesk` and `rescue` leave such windows in place (`WorkspaceState+Switch.swift:122`, `WorkspaceState+Relaunch.swift:100`).
- **Order.** In `apply`, fills happen where newcomers join today, after the left-button guard (`WorkspaceState+Observed.swift:185-188`), so nothing fills during a drag. The batch keeps the order `Effect.swift:4-6` states: every restore (the comeback's or re-assert's, then the fills'), then every park (theirs, then the fills', then the re-parks), then the focus. Today `apply` returns `moves + reparks + comeback.focus` (`:194`), and `moves` can hold parks.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift, Sources/KokoCore/Workspace/FingerprintMatch.swift, Tests/KokoCoreTests/FingerprintMatchTests.swift, Tests/KokoCoreTests/FillMissingMemberTests.swift, Tests/KokoCoreTests/Support/Fixtures.swift, Tests/KokoCoreTests/RelaunchTests.swift, .scratch/mvp-01-one-display/spec.md

**Files, in detail:**
- Sources/KokoCore/Workspace/WorkspaceState+Observed.swift
- Sources/KokoCore/Workspace/WorkspaceState+Membership.swift
- Sources/KokoCore/Workspace/FingerprintMatch.swift (new; the matcher. The name is a proposal, which Issue 09 also uses: the GLOSSARY avoids "restore" and "reconcile" for the matching step and calls it a re-match)
- Tests/KokoCoreTests/FingerprintMatchTests.swift (new)
- Tests/KokoCoreTests/FillMissingMemberTests.swift (new)
- Tests/KokoCoreTests/Support/Fixtures.swift (only if Issue 01 left no helper that builds a state with a missing member)
- Tests/KokoCoreTests/RelaunchTests.swift (only if Q4 is answered (b))
- .scratch/mvp-01-one-display/spec.md, the `observed` row (:265 at 010992d): "A new managed main-display window joins the active workspace" gains the MVP 02 exception, after Issue 01's edit of the same row

**Blocked by:** 01

**Status:** needs-info

**Notes:**

- Why needs-info: Q2 sets a matcher row and which workspace gets the window, Q3 decides whether a window whose title arrives late can fill (and whether a shown window may move), Q4 decides whether relaunch returns the fill's effects, and Q5 whether exact title stays the only key. Q1 is answered (Comments).
- Issue 01 must be done first: it adds the missing member (a member with no window and a fingerprint snapshot) and copies the fingerprint into it (`joinActiveWorkspace` sets `Member.fingerprint` to nil today, `WorkspaceState+Membership.swift:16`). Only a real app quit makes a missing member (Issue 01), so a matching window comes from a new process of its app; the tab-swap rule, which takes only gone windows of running pids (`WorkspaceState+Observed.swift:130-143`), never sees it.
- Where a new window joins today, at 010992d (Issue 01 moves these lines):
  - `decide` collects newcomers: a candidate koko does not track, managed by eligibility, centred on the main display (`WorkspaceState+Observed.swift:110-126`); a tab swap is taken out of them (`:128-143`, `Decision.newcomers` `:49-51`).
  - `apply` forgets gone windows first (`:169-172`), so a member made missing by a quit in this observation can be filled by a newcomer of the same observation. It follows comebacks before newcomers join (`:176`), so "active" means the workspace the desk is on after a comeback's switch. It returns early while the left button is down (`:185`), then calls `joinActiveWorkspace` for each newcomer (`:186-188`), which gives no effect.
  - `joinActiveWorkspace` (`WorkspaceState+Membership.swift:6-21`) tracks the window shown at its frame with `Fingerprint(app:title:)` (empty title stored as nil, `:14`) and makes a new member with a `.free` placement at that frame (`:16-19`).
  - Eligibility (`Sources/KokoCore/Eligibility/Eligibility.swift:4-10`, `30-43`): a window that passes the rule is managed on the first observation that sees it; one that fails is decided again on each observation for 5 s (`settlingTime`, `:10`, `:36`). A window still undecided is no newcomer, so it cannot fill; it is matched on the observation it becomes managed in, with whatever title it has then.
  - No path today makes a newcomer a member of a non-active workspace or parks it. Parking goes through `assertDesk` (`WorkspaceState+Switch.swift:112-137`) and `parkPosition(of:on:)` (`:140-143`).
- The fingerprint today (`Sources/KokoCore/Workspace/Fingerprint.swift:1-11`) holds `app` and `title` only; the title is the last non-empty one (`refresh`, `WorkspaceState+Observed.swift:261`). A missing member whose window never had a title has `title == nil`: it is never filled by this Issue, only by Issue 10's claim. A test pins that nil never equals nil here.
- Same title in the same app: the matcher is one to one. Two new windows and two missing members with one title, in one observation, fill one each; a third window joins the active workspace. Chrome restores a session's windows in one observation (mvp-01-hardening #06 Comments: four windows in one state write).
- Retitling: a window that joined with an empty or other title and later shows a missing member's title stays where it is and the member stays missing (UX-16), unless Q3 chooses otherwise. One test pins it, since `refresh` (`:261`) updates the title of a tracked window and an implementer could hook the matcher there.
- Build mode: no special case. Invariant 4 holds in building too (`WorkspaceState+Invariants.swift:52-57`).
- Relaunch in the same boot session calls `observe` and drops its effects (`_ = observe(observation)`, `WorkspaceState+Relaunch.swift:50`), then `takeVisibilities` (`:62-80`) and `assertDesk` (`:53`). A member of another workspace filled there is parked anyway: `takeVisibilities` marks it shown and `assertDesk` parks it. A member of the active workspace is not moved: the state records it at the placement's frame until the next observation refreshes it, and the window stays where it opened. See Q4. Issue 03 rewrites relaunch for another boot session.
- Issue 06 (Blocked by 01 and 02) keeps a window moved to another display as a missing member with a marker, the window's last live binding, and matches it exactly when it comes back to the main display; the rule for a member of a non-active workspace applies to it too. Nothing to build here.
- No settle or re-check for a window the user opened: one restore. mvp-01-hardening #06 saw no window change its frame after coming on screen (Notes, Obsidian, Affinity, Chrome), so one restore is expected to stick; the Engine already ignores the window's position while the restore is under way (`windowsBeingMoved`, `Sources/KokoPlatform/Engine/Engine.swift:223`).
- **Test first**, in KokoCore with fake states. Run the tests and see them fail before the change. Use table tests where rows share a shape (SW-20). The existing test `a new managed main-display window joins the active workspace with a free placement at its frame and no effects` (`ObservedTests.swift:39-68`) already pins a join with no missing member; it is not repeated.
- Every existing test passes unchanged, the random sequences included (RandomSequenceTests, EngineRandomSequenceTests). If one must be edited, stop and report.
- **Open for the owner, Q2. Matching members in both the active workspace and another one:**
  - (a) The active workspace's member first, then the others by lowest member id: the window lands where the user is looking, and the other workspace's member stays missing.
  - (b) The lowest member id across every workspace (member ids come from one counter, so the oldest member): the order ignores where the user is, and the window the user just opened can be parked although the active workspace waits for it too.
- **Open for the owner, Q3. A window whose title arrives after it joined** (Chrome often opens with an empty title; how often its first managed sighting has none was not measured, mvp-01-hardening #06 logged frames, not titles):
  - (a) Match only on the observation the window joins. Simplest, and the retitle test holds as written; a window whose title comes later stays a free member where it opened, and the missing member stays missing until Issue 03's re-match or a launch claim (Issue 10).
  - (b) A newly joined window may still fill a missing member when its first non-empty title arrives within a short time (for example eligibility's 5 s), unless the user has moved or dropped it. Catches Chrome's case; moves a window that is already shown (and, under Q1's answer, may park it), needs a transient per-window mark (like eligibility's `firstSeen`) and a rule for when it ends, and draws the UX-16 line at "moved by the user" instead of "already shown".
  - (c) Hold the join until the window has a non-empty title or a timeout passes. Matches on the right title; for that time the window belongs to no workspace, so a switch leaves it on screen over the other workspace.
- **Open for the owner, Q4. Relaunch in the same boot session:**
  - (a) Accept that a window that opened while koko was down fills a member of the active workspace in the state but is not moved into its zone: a rare, visible glitch, no code.
  - (b) The relaunch returns the fill's restore too, with one RelaunchTests test.
- **Open for the owner, Q5. Exact title only, as the spec decides for this Issue.** Generic titles collide: a missing Chrome member titled "New Tab" or a Terminal member titled "~" is filled by the next such window of that app, possibly not the one the user meant; and a reopened app whose windows have new titles fills nothing until a launch claim (Issue 10). UX-16 says "waiting for that app", which reads wider than a title.
  - Keep exact title (the spec).
  - Add a narrow rule here, for example: exactly one missing member of the app and exactly one new window of it fill each other. Story 11's guessing is planned for the re-match only (Issues 09 and 03), so this widens the fill rule at `spec.md:36`.

**Rules:** SW-13, SW-20, SW-23, SW-29, SW-30, SW-42, SW-43; ADR-0002 (the fill moves the window only through an Effect), ADR-0003 (parking), ADR-0005; UX-16.

- [ ] The tests fail first, then pass.
- [ ] Table tests for the matcher: same app and title pair; another app with the same title, another title, and a nil or empty title on either side do not; in one workspace, two members and one window pair the lowest member id; two members and two windows of one title pair one each; three windows and two members leave the third unpaired; members in the active and another workspace pair as Q2 decides.
- [ ] A reducer table test, rows `.zone` and `.free`: a new window whose app and title match a missing member of the active workspace becomes that member's window (same member id, placements unchanged, `fingerprint` nil, no new member) and the observation returns exactly one restore, to the zone frame or to the free frame.
- [ ] A reducer test: a new window whose app and title match a missing member of a workspace that is not active becomes that member's window, parked with its opening frame as last shown frame, and the observation returns exactly one park, at its park point; a switch to that workspace then restores it to its placement.
- [ ] A reducer test: the same match during show all gives no effect and leaves the window shown; the next switch parks it.
- [ ] A reducer test: with a missing Chrome member present, a new Chrome window with another title joins the active workspace as a new member at its own frame with no effect, and the missing member stays missing.
- [ ] A reducer test: a window that joined with an empty title, then is observed with the missing member's title, gets no effect and the member stays missing (rewritten if Q3 chooses (b) or (c)).
- [ ] A reducer test: a matching new window in native fullscreen is bound to the member with no effect.
- [ ] A reducer test: a comeback that switches the desk and a fill of the new active workspace's member in one observation return the comeback's restores, then the fill's restore, then the parks, then the focus.
- [ ] A RelaunchTests test, only if Q4 is answered (b).
- [ ] Invariants hold after every step of these tests (SW-23).
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: a new window that matches a missing member of a workspace that is not active becomes that member's window and is parked (Q1, option (b)). This also applies to a window dragged back from another display (Issue 06).
- 2026-11-19, triage: only a real app quit makes a missing member (Issue 01); closing the last window of an app that keeps running forgets its member. Apart from Issue 06's members, a matching window therefore belongs to a new process of its app.
- 2026-11-19, triage: full split into 15 Issues. The fingerprint grows in Issue 08 and this matcher becomes the scored assignment in Issue 09; a launch claim fills after this matcher, in Issue 10; Issue 06 is Blocked by 01 and 02.
