# 06: A window moved to another display stays as a missing member

**What to build:** until MVP 03 Issue 01 lets windows on every display be members, a window that leaves the main display stays in its workspace as a missing member instead of being forgotten (E15), under show and reopen. Under forget it is forgotten as today. The member keeps its app, its placements in every configuration and the fingerprint snapshot that Issue 01 takes, with no window. It also keeps a marker: the window's last live binding. When the window comes back to the main display, the marker matches it exactly, whatever its title has become. Its tracked-window record is dropped as today, because invariant 8 keeps every tracked window on the main display. This rule has an Issue of its own (roadmap decision 6b). Keeping such a member out of the missing-apps HUD and out of reopen launches while its app runs (roadmap decision 6a) is Issue 15.

- **Two routes forget the window today, and both change.** The rule reads the closed-app policy of the member's workspace:
  - `observe`: `apply` merges `Decision.gone` and `Decision.leftForAnotherDisplay` and forgets both. Split that loop. Gone windows take Issue 01's quit-or-close handling. Windows left for another display become missing members under show and reopen, and are forgotten under forget. Keep the window-key order.
  - The drop with the cursor on another display calls `forgetWindow`. It follows the same rule.
- **One mutator.** Use the "become missing" mutator that Issue 01 adds, and do not write a second copy. Set the marker from the record's `binding` before the record is dropped. `forgetWindow` stays for the forget policy, for a window closed while its app runs, and for relaunch, which keeps forgetting unmatched records until Issue 03.
- **The marker.** An optional `LiveBinding` on `Member` (working name `lastBinding`) holds the window's pid, process start and window id. Only a missing member made by this Issue holds one. It is cleared whenever the member gets a window again, by its marker or by any other fill. It is persisted with the member.
- **The way back.** A newcomer matches a marker when its app's pid and window id equal the marker's, and its app's process start is within `processStartTolerance` of the marker's (as relaunch's `isLive` compares them, WorkspaceState+Relaunch.swift:37-42). Newcomers are untracked managed windows centred on the main display, taken after the left-button guard. Such a window fills the marked member before Issue 02's title matcher runs (the full fill order is in Issue 10's Notes), and is filled the way Issue 02 fills a member:
  - in the active workspace it is restored to the member's placement;
  - in a workspace that is not active it becomes that member and is parked (owner, 2026-11-19).
  - No new member is minted.

**Files:** Sources/KokoCore/Workspace/Member.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Sources/KokoCore/Workspace/ClosedAppPolicy.swift, Sources/KokoCore/Workspace/FingerprintMatch.swift, Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoCoreTests/DropTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift

**Files, in detail:**
- Sources/KokoCore/Workspace/Member.swift
- Sources/KokoCore/Workspace/WorkspaceState+Observed.swift
- Sources/KokoCore/Drag/WorkspaceState+Pointer.swift
- Sources/KokoCore/Workspace/ClosedAppPolicy.swift (doc comment only)
- Issue 02's matcher file (Sources/KokoCore/Workspace/FingerprintMatch.swift, if Issue 02 keeps that name), only if the marker match lives there
- Tests/KokoCoreTests/ObservedTests.swift
- Tests/KokoCoreTests/DropTests.swift
- Tests/KokoCoreTests/RuntimeStateCodecTests.swift

**Blocked by:** 01, 02

**Status:** needs-info

**Notes:**

- **Why needs-info:** only the owner's approval of the two test changes under "Open for the owner" is missing. Once it is recorded under Comments, this Issue is ready-for-agent. The other open questions about such members are Issue 15's: what "its app runs" means, a window closed on the other display, and the bar's `missing` flag. They change none of the criteria here.
- **Test first**, reducer tests with the invariants after every step (SW-23), table-shaped over `ClosedAppPolicy` where the policy is the only change (SW-20). Run them and see them fail before the change.
- **The routes, checked at 010992d.**
  - `refresh` returns `.leaves` when all of these hold (WorkspaceState+Observed.swift:292-293):
    - the window is shown;
    - koko is not still moving it (:277);
    - it is not at its own park point, unless it is left alone (:287-291);
    - its centre is on another display;
    - the displays are settled.

    Its title is refreshed earlier in the same pass (:261), so the snapshot has the latest title.
  - `decide` keeps these windows in `Decision.leftForAnotherDisplay` (:43-45, filled at :101 and :106, skipped at :114).
  - `apply` unions them with `gone` and forgets both (:169-172).
  - The drop forgets at Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:59-62. It runs only for a shown member of the active workspace outside show all (:53-57). It tests the cursor, not the window's centre.
  - `forgetWindow` is WorkspaceState+Membership.swift:27-39. Its third caller is relaunch (WorkspaceState+Relaunch.swift:45).
- **The record cannot stay.** Invariant 8 reports any tracked window off the main display (WorkspaceState+Invariants.swift:89-92). InvariantTests `the checker reports a tracked window on another display` (:147) pins it and stays unchanged.
- **While the window is away**, every scan sees it in its app's answer and skips it:
  - no tracked key matches it (Observed.swift:113);
  - only a managed window centred on the main display can join (:120-121), pinned by ObservedTests `a new window on another display or an unmanaged one does not join` (:70).

  Nothing changes and no effect is returned. A newcomer joins only once the left button is up (:185-188). The window comes back by a drag. It also comes back when the other display is unplugged and macOS moves the window to the main display; `joining` does not depend on `isSettled` (:110-125).
- **Why a marker never matches after a reboot:** `LiveBinding` is pid, process start and window id (LiveBinding.swift:3-15). The process start is `p_starttime`, a wall-clock time (Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:139-144). A process from another boot cannot fall within `processStartTolerance` (0.5 s, WorkspaceState+Relaunch.swift:4), so relaunch needs no change for the marker.
- **Persisted with no migration step.** `Member` uses the synthesized `Codable` (Member.swift:3), so an optional field missing from an older file decodes as nil. `TrackedWindow.parkedTopLeft` does the same (TrackedWindow.swift:13-20), tested at RuntimeStateCodecTests.swift:177-194. `RuntimeStateCodec.migrations` stays empty (RuntimeStateCodec.swift:13) (SW-35).
- **Known behaviour, not handled here:**
  - The window's id changes on a native-tab swap (ADR-0004). After a swap while the window is away, the marker no longer matches. Issue 02's title matcher can still fill the member.
  - While the window is away, its member is an ordinary candidate for Issue 02's title matcher. Another window of the app with the same title can fill it, which clears the marker. The window then comes back as a new member at its own frame.
  - A drop with the cursor on another display while the window's centre is still on the main display makes the member missing. The next observation matches the window by its marker and restores it to its placement. Today it is forgotten and joins again at a free placement at its frame.
- **Tests that pin today's forget.** The owner's E15 and the 2026-11-19 decision cover the changes to the two tests the first version of this Issue named. Each is updated to the missing member, never by dropping a check:
  - ObservedTests `a window now centred on another display, with the display configuration unchanged, leaves its workspace` (:176-192). It runs under the default policy. Its checks at :190-191 now expect member 2 with no window and its placement. Rename it to say the window stays as a missing member.
  - DropTests `a drop with the cursor on another display takes the window out of its workspace` (:124-136). Its checks at :133-134 now expect member 1 missing, with its placement. Rename it the same way.

  - Issue 01's tests that a window dropped with the cursor on another display, and one observed centred on another display, still leave under show. Issue 01 wrote them for this Issue to change.

  Two more tests pin the forget, and their change is open below:
  - the four `stays: false` rows (:264-272, :276-279) of ObservedTests `a shown window centred on another display stays in its workspace only while at its own park point and not left alone` (:255-328). Their `else` branch (:323-327) expects member 2 gone;
  - ObservedTests `a window seen shown on the main display no longer counts as at the position it was observed parked at` (:463-493). Its last check (:492) expects member 2 gone.

  The record is still dropped, so these should pass unchanged:
  - RandomSequenceTests' `leaves` (:111) and `dropsOnAnotherDisplay` (:167-168, asserted at :217), which count window records that go;
  - InvariantTests :147.

  Any other existing test that fails: stop and ask.
- **Doc comments these changes make wrong:**
  - `observe` (WorkspaceState+Observed.swift:4-9);
  - `apply` (:152-157);
  - the drop rule (WorkspaceState+Pointer.swift:42-44);
  - `ClosedAppPolicy` (ClosedAppPolicy.swift:1-2), where Issue 01 leaves it.
- **Other Issues.** Issue 03's relaunch and Issue 09's assignment see these members as missing members. Neither needs the marker. Issue 15 reads the marker to tell these members from quit ones.
- **Transitional:** MVP 03 Issue 01 removes this rule or narrows it to a display that is no longer connected (MVP 03 spec, triage note B10). The marker lets MVP 03 tell these members apart. That Issue's file does not mention the rule yet.
- **Open for the owner:** approval to change the two tests above that the first version of this Issue did not name. Both run under the default policy. Options:
  - (a) Set their workspace to forget, keep every check unchanged, and let them pin the forget row. Their table and the park-point logic they test stay as they are.
  - (b) Keep the default policy and change the expected outcome to member 2 missing, with its placement and marker. The park-point test is then renamed, since "stays in its workspace" no longer tells the rows apart.

**Rules:** SW-20, SW-23, SW-29, SW-35.

- [ ] Reducer tests, under show and reopen: a shown window observed centred on another display, with the displays settled, leaves a member of its workspace. The member has its app, its placements in every configuration, the fingerprint snapshot, the window's last live binding as its marker, and no window. The window is no longer tracked, and no effect is returned.
- [ ] The same for a window dropped with the cursor on another display.
- [ ] Reducer test: under forget, both routes forget the window as today.
- [ ] Reducer test: a later observation that still sees the window on the other display changes nothing.
- [ ] Reducer tests (one table): the window is seen centred on the main display again, once the left button is up, after a drag back and after the other display is removed. It fills its member by the marker, with a title other than the snapshot's. In the active workspace it is restored to the member's placement. In a workspace that is not active it is that member's and is parked. No new member is minted, and the marker is gone.
- [ ] Reducer test: a newcomer with the marker's pid and window id but a process start beyond `processStartTolerance` does not match the marker.
- [ ] Reducer test: a fill by Issue 02's title matcher clears the marker.
- [ ] A codec test: a member with a marker round-trips, and a runtime-state file without the field decodes with no marker.
- [ ] The tests in the Notes are updated as they say, and the two open ones as the owner chose; invariants hold after every step.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: the owner decided the rule applies only under show and reopen; under forget the window is forgotten as today.
- 2026-11-19, triage: the owner split the old Issue in two. This one, blocked by 01 and 02, makes the member and keeps a marker: the window's last live binding, so the window is matched exactly when it comes back to the main display. Issue 15, blocked by 04 and 06, keeps such members out of the HUD and reopen while their app runs.
- 2026-11-19, triage: the owner decided that a new window matching a missing member of a workspace that is not active becomes that member and is parked, as Issue 02 says. This also applies to a window dragged back from another display.
- 2026-11-19, triage: mvp-01-hardening #04 is done (e430515). `Decision.leftForAnotherDisplay` exists, and only `apply`'s union still forgets these windows.
