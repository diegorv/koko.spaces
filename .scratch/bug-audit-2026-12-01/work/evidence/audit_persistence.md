# Recover the desk only after the first usable launch observation

Confirmed P1 on 8a893529. A same-boot relaunch on a locked screen or during a display-less wake can remove every previously open window's membership, its placements and the identity that would restore them. This requires the successful CoreGraphics inventory to omit the windows while their owning PID still runs. Production frequency is unknown. The fixture confirms the consequence and the unlocked control.

The persisted fixture has a live window in hidden workspace 1 while workspace 2 is shown. Pass the same locked snapshot, live PID with no listed window, to (a) a running reducer and (b) a reducer resuming the saved bytes. Running retains its single member. Relaunch forgets the window, records no waiting place, and the codec round-trip retains that loss. Passing the complete, unlocked snapshot afterwards admits the same window as a new member in workspace 2. A display-less snapshot reproduces the same outcome, while an unlocked, complete relaunch retains workspace 1.

At `Sources/KokoPlatform/Engine/Engine+Launch.swift:57` any non-nil snapshot is accepted. `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:96-109` trusts the CG list before the normal locked/display guard. `Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift:188-199` forgets an unmatched binding whose process is still alive. `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:153` removes the membership and stored placements. Engine persists the new state at `Sources/KokoPlatform/Engine/Engine.swift:486`. The safety contract appears in `docs/spec/windows-come-and-go.md:163-169`.

Isolated harness run (no user desk interaction):

```sh
swiftc -package-name koko_spaces_github -I .build/debug tmp/audit-2026-12-01/persistence/main.swift .build/debug/KokoCore.o -o tmp/audit-2026-12-01/persistence/check
tmp/audit-2026-12-01/persistence/check
```

Observed output on the auditor's Mac (exit 2; both expected memberships failed):

```text
locked runningCount=1 durableAfterLaunch=0 waiting=0 ownerAfterUnlock=2 expectedOwner=1 keptMembership=false
zeroDisplays runningCount=1 durableAfterLaunch=0 waiting=0 ownerAfterUnlock=2 expectedOwner=1 keptMembership=false
control runningCount=1 durableAfterLaunch=1 waiting=0 ownerAfterUnlock=1 expectedOwner=1 keptMembership=true
```

Change the Engine launch loop to defer reconciliation, persistence and effects until an unlocked snapshot with a usable main display arrives; keep ordinary retry, trust revocation and prompt termination behavior. Verify with Engine and a fake scheduler: read one of each bad snapshot, assert original disk bytes and zero launch effects, supply the valid one, then require old workspace, member, window key and placement. Keep a control ensuring that a genuinely closed window missing from a readable, valid unlocked inventory is still forgotten. Relevant acceptance scenario: `E2E: quick, koko-01`, supplemented by the deterministic tests. No hand run conducted.

Prior audit Issue 03 is related but separate: it protected an absent CG inventory (`nil`) from conversion into an empty observation. Both fixtures above already produce a valid observation object, and the engine guards only absence. Prior Issue 04 already tracks duplicate persisted workspace numbers; malformed input of this type is excluded as a duplicate.

Reviewed RuntimeState codec, persisted state, serialized runtime/mirror writers, startup and termination, prior audit issues and current safeguards. The documented runtime-write failure that permits window effects is a known trade-off/open point in `docs/spec/persistence-and-recovery.md:301` and has no new production-frequency data here. No additional P0 identified.
