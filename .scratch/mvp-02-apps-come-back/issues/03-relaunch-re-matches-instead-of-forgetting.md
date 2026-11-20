# 03: Relaunch re-matches instead of forgetting

**What to build:** after the Mac restarts, koko's relaunch pairs the windows it remembers with the windows that exist now, using 09's assignment, instead of forgetting every record. Windows land back in their workspaces rather than all joining the active one ([spec](../spec.md) stories 10 and 11, release gate item 2).

- **Today** `relaunch` (Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:22-54) keeps a record only when `isSameBoot && isLive(binding)` (:37-44) and forgets every other record (:43-46). Then `observe` (:50, effects dropped) has every unknown managed main-display window join the active workspace, and `takeVisibilities` (:52), `rescue` and `assertDesk` (:53) follow. Boot sessions are told apart by `persisted.bootSession == bootSession` (:25); the id comes from `kern.bootsessionuuid` (Sources/KokoPlatform/BootSession/BootSessionReader.swift:6-27, MVP 01 Issue 23 at 5362f74), which settled the "kern.boottime vs bootsessionuuid" note in the MVP 01 ledger (:90).
- **New order in `relaunch`:**
  1. A record live in the same boot is kept as today.
  2. These go to 09's assignment, per bundle id. Remembered: the remaining records (every record after a reboot; in the same boot, as Q2 decides) and every missing member. Observed: the managed candidates (`eligibility.isManaged`, as `rescue` checks at :102) that no kept record holds, centred on the main display or on no display. A window centred on another display is not paired: it stays outside koko, as `observe` leaves it (Issue 06 covers its member).
  3. **A paired record** keeps its window key, members, placements and `lastFocused`, and takes the observed window's live binding, the way a tab swap re-binds (WorkspaceState+Observed.swift:162-163). This is the R1/R2 reading of Q10; under refuse, the record is dropped and its member is filled as below. **A paired missing member** gets the window the way Issue 02's fill gives it one; `relaunch` returns that fill's restore for a member of the active workspace, and a member of another workspace is parked. A guessed pair is marked as Q4 decides.
  4. **An unpaired record** becomes a missing member through Issue 01's mutator, as if its app had quit (subject to Q3 for a workspace whose policy is forget). **An unpaired missing member** stays missing. A failed match never deletes a member.
  5. Then, as today: `observe`, `takeVisibilities`, `rescue`, `assertDesk`. A re-matched record of a workspace that is not active is parked by `assertDesk` (WorkspaceState+Switch.swift:129-131), subject to Q9. `relaunch` returns `rescue`, then the fills' restores, then `assertDesk`, so every restore still comes before every park (Sources/KokoCore/Events/Effect.swift:3-6).
- **Spec rows.** The `launched(persisted, …)` rows of `.scratch/mvp-01-one-display/spec.md` (:263 same boot, :264 other boot) are rewritten to this rule. Row :264's "all window records and members are dropped; every managed main-display window joins the active workspace; nothing is parked" goes.
- The doc comment of `relaunch` (:6-21) says "Unmatched records are forgotten (MVP 01)"; it is rewritten.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift, Sources/KokoCore/Workspace/Member.swift, Sources/KokoCore/Debug/DebugWindowList.swift, Tests/KokoCoreTests/RelaunchTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, .scratch/mvp-01-one-display/spec.md

**Files, in detail:**
- Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift
- Sources/KokoCore/Workspace/Member.swift and Sources/KokoCore/Debug/DebugWindowList.swift (only under Q4 (a))
- Tests/KokoCoreTests/RelaunchTests.swift
- Tests/KokoCoreTests/RandomSequenceTests.swift and Tests/KokoCoreTests/Support/RandomEvents.swift (only as approved under Q10)
- .scratch/mvp-01-one-display/spec.md (:263-264)

**Blocked by:** 01, 09

**Status:** needs-info

**Notes:**

- Why needs-info: Q2, Q3, Q4 and Q9 change what the reducer tests expect. Q10 and Q11 are the owner's approval of the existing tests this Issue changes; no existing test changes until that approval is recorded under Comments.
- Issue 01 leaves missing members in the persisted state, and they survive a relaunch in either boot session (`relaunch` replaces the state with the persisted one at :26 and forgets only window records at :43-46). This Issue is what pairs them with windows at login.
- A re-bound record of the active workspace is not moved into its placement: as in the same boot today, `assertDesk` restores only parked members (WorkspaceState+Switch.swift:124-128). Its frame is the one the app reopened it at, taken by `observe`'s refresh (WorkspaceState+Observed.swift:278-279).
- mvp-04-edit-and-share's spec (A5) cites "#03 (re-match)". The assignment itself is 09; this Issue is where relaunch uses it.
- **Existing tests that pin today's forgetting** (Tests/KokoCoreTests/RelaunchTests.swift at 010992d). With the owner's approval (Q11), each is updated by changing its expectation to the new rule, never by dropping a check. These expectations assume R1 or R2; under refuse, the keys in them change and they are rewritten when the answer is recorded.
  - `after a reboot workspaces, numbers, names and zone layouts are kept, every window joins the active workspace, and nothing is returned` (:343-394). Windows 11 ("~") and 12 ("vim") re-match records 1 and 2 by exact title. The expectations become: window keys 1 and 2 are bound to windows 11 and 12; member 1 stays in workspace 1 with its right-half zone placement, member 2 in Music with its free placement, and `lastFocused` is kept; Notes' window 21 (untitled, no record) joins Music, the active workspace, under key 3; the effects are exactly one park, of key 1 (window 11), since workspace 1 is not active. Q9 does not change this test: both pairs are exact titles. Rename it to say windows re-matched by title return to their workspaces and an unknown window joins the active one.
  - `after a reboot a managed window centred on no display is rescued and nothing on screen moves` (:320-338). Window 11 ("~") now re-matches record 1 and is no longer an unknown window, so it is not rescued; and window 12, observed on the main display, re-matches record 2 of workspace 1 and is parked, so "nothing on screen moves" no longer holds. Giving window 11 another title is not enough: under Issue 09's Q5 (a) it still pairs with record 1 by creation order, and window 12 is still parked. Proposed change: observe the windows of the same-boot rescue test (:296-307: Terminal's 11 and 12 at the park point, Chat's 31 at its frame, Notes' 21 "Groceries" at the park point) with `bootSession: otherBoot`. Terminal's and Chat's windows re-match records 1-3 and stay where they are; Notes has no record, so window 21 is rescued. Expect exactly one restore, of window 21 to `centred(notesFrame)`, with window 31 shown and windows 11 and 12 parked.
  - Only under Q2 (a): `in the same boot a window whose process start differs by more than half a second is dropped` (:70-92). The restarted Terminal's windows "~" and "vim" re-match records 1 and 2 by title and keep keys 1 and 2, members 1 and 2 and the zone placement. Rename it to say the records are re-matched by fingerprint.
  - RandomSequenceTests: see Q10.

  Any other existing test that fails: stop and ask.
- `leaves > 0` (RandomSequenceTests.swift:188) and `dropsOnAnotherDisplay > 0` (:217) count records that disappear on an `observed` (:111) and on a pointer-up (:167-168). This Issue does not change their meaning, but any behaviour change, R2 included, shifts each seed's sequence, and a guard counter could fall to 0 for one seed. If that happens: stop and ask. Do not change seeds or the run length without approval.
- **Test first**: write the reducer tests, run them, and see them fail before the change.

**Rules:** SW-23, SW-35 (no persisted shape change here, unless Q4 (a): then an optional field, as in 08), SW-47; ADR-0002, ADR-0005.

- [ ] Reducer tests for `launched` from another boot session: a record re-matched by document, by exact title and by normalized title each keeps its window key, members and placements, bound to the new window; two untitled Terminal windows are re-matched by frame and creation order and marked guessed (as Q4 decides); a record with no match leaves a missing member (as Q3 decides); a missing member already in the file is filled by a matching window, restored to its placement in the active workspace and parked in another.
- [ ] A reducer test: after a reboot, a window centred on another display is paired with nothing and its record does not take it.
- [ ] A reducer test: after a reboot, a guessed pair with a record of a workspace that is not active is parked, or not made, as Q9 decides.
- [ ] Only under Q2 (a): a reducer test for the same boot session in which Terminal restarted while koko was stopped and its windows re-match by title; and one in which a Terminal window closed while Terminal kept running, whose record is forgotten.
- [ ] Invariants hold after every step of these tests (SW-23).
- [ ] The existing tests named in Notes are updated as approved (Q10, Q11); every other existing test passes unchanged.
- [ ] The MVP 01 spec rows :263-264 state the new rule.
- [ ] The typecheck check and the full suite pass.

**Open for the owner** (numbered as in the triage report):

- **Q2. Same boot, an app restarted while koko was stopped.** (a) The records whose app's process is gone (its pid not running, or a process start more than `processStartTolerance` off) go through the assignment too, with every missing member: their windows keep their workspaces, and RelaunchTests :70-92 changes. A record whose app still runs with the same process but whose window id is gone was closed while koko was stopped and is forgotten, as closing a window is (owner's decision on Issue 01). (b) They are forgotten as today: only a reboot re-matches, an app restarted while koko was stopped loses its members, and in the same boot a missing member is filled only by Issue 02's fill in `observe`.
- **Q3. Unmatched records after a reboot, in a workspace whose policy is forget.** (a) Forgotten, as if the app quit (policy first; the same rule the owner chose for Issue 06 under forget). (b) Kept as missing members ("never deleted by a failed match" first). The workspace then shows missing apps although its policy is forget.
- **Q4. The guessed mark: where it lives and when it ends.** (a) A flag on the member, persisted as an optional field, shown in Debug > tracked windows (DebugWindowList.swift) and cleared by the user's next drop or send of that window. (b) A flag in the state only, for tests and the log; GLOSSARY.md:173-174 ("marked so the user can tell it from a sure match") is then reworded. (c) Shown in the UI, which no story asks for. Release gate item 2 ("guessed matches are the exception") needs some way for the human to count them.
- **Q6. Windows that open after koko launched at login.** (a) As the spec says: only document or exact title fills them in `observe` (Issue 02, 09). Untitled late windows join the active workspace, so release gate item 2 can fail when koko starts before the apps restore their windows. (b) For a set time after a reboot launch, or until each app's first answered observation, the full assignment runs on that app's windows: a transient state, and guessed pairs outside relaunch. Neither changes what this Issue builds; (b) would be a further Issue.
- **Q9. Parking at login.** A window that fills a missing member of a workspace that is not active is parked (owner's decision on Issue 02); this asks whether a pair made at relaunch follows it when the pair is guessed. (a) Every re-matched record or member of a workspace that is not active is parked, guessed ones included: the workspaces are whole, and a wrong guess hides a window off screen. (b) Guessed pairs with a record or member of a workspace that is not active are not made: the window joins the active workspace and the member stays missing. Fewer windows vanish; more windows land in the active workspace. Under both, MVP 01's "nothing is parked after a reboot" goes.
- **Q10. RandomSequenceTests.** Today, at Tests/KokoCoreTests/RandomSequenceTests.swift:135-138:

  ```swift
  } else {
      rebootRelaunches += 1
      #expect(kept == 0, "seed \(seed): a window record survived a reboot")
  }
  ```

  The random desk's "reboot" only bumps the boot session (Tests/KokoCoreTests/Support/RandomEvents.swift:275). Apps keep their pids (and so their process starts, :588) and windows keep their ids. Under this Issue every record whose title or frame still matches is kept, so `kept == 0` fails. Three answers:
  - **R1, minimal.** Replace the `#expect` with a counter, declared next to `rebootRelaunches` (:58) and guarded at the end next to it (:196):

    ```swift
    var rebootRematches = 0
    ...
    } else {
        rebootRelaunches += 1
        rebootRematches += kept
    }
    ...
    #expect(rebootRematches > 0, "seed \(seed)")
    ```

    What it loses: the random run then checks nothing about reboots beyond the invariants. The direct RelaunchTests carry the rule, in line with E7 ("direct tests only").
  - **R2, R1 plus a real reboot.** In `RandomEvents.relaunched(from:)` (:275), a reboot also gives every app a new pid from `nextPID` and every window a new id from `newWindowID()`, keeping titles, frames and subroles; `parked` is remapped to the new ids and `lingering` is cleared. In the reboot branch, add:

    ```swift
    for workspace in before.workspaces where workspace.closedAppPolicy != .forget {
        let after = Set(state.workspaces.first { $0.id == workspace.id }?.members.keys ?? [])
        #expect(
            Set(workspace.members.keys).isSubset(of: after),
            "seed \(seed): a reboot deleted a member of a workspace that keeps missing apps")
    }
    ```

    With new ids, `kept > 0` can only come from fingerprint matching, and the subset check pins "never deleted by a failed match". What it costs: a test-support change, and every seed draws a different sequence.
  - **Refuse.** Re-matched records get new window keys: the record is dropped and the window fills the member as Issue 02's fill does, so `kept == 0` stays true and its message stays accurate. Step 3 changes to that, and every re-matched window of the active workspace is restored to its placement like a fill (under R1 and R2 a re-bound record stays at the frame the app reopened it at, see Notes).
- **Q11.** Approve the three RelaunchTests changes listed in Notes (the third only under Q2 (a)).

## Comments

- 2026-11-19, triage: the owner chose the full split (15 Issues). Issue 03 keeps the number other features cite and becomes the relaunch re-match; the fingerprint fields went to 08 and the scored assignment to 09. Blocked by 01 and 09.
- 2026-11-19, triage: only a real app quit makes a missing member; closing the last window of an app that keeps running forgets the member (Issue 01). Here: an unpaired record becomes missing only because its app is gone, and under Q2 (a) a record whose window closed while its app kept running is forgotten.
- 2026-11-19, triage: a new window that matches a missing member of a workspace that is not active becomes that member and is parked (Issue 02). Here: a missing member paired at relaunch is filled the same way.
- 2026-11-19, triage: a window moved to another display stays a missing member under show and reopen and is matched exactly when it comes back (Issue 06). Here: a window centred on another display is not paired at relaunch.
