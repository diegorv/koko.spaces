# 07: `koko state` shows pending moves and the windows koko does not track

**What to build:** On 2026-11-27 two questions had no answer in `koko state`:

- Had a park or restore landed yet? A reply means koko wrote the state, not that the windows moved.
- Why was a Chrome window ("Magic App …", frame (106, -148) 1708×1237, centre inside the Dell) listed by macOS but absent from koko?

With this Issue, `koko state` (live only) gives each window `pendingMove` (`"park"`, `"restore"` or `null`). It also gives a top-level `untracked` list of the windows of regular apps that koko saw and does not manage, each with its reason.

**Files:** Sources/KokoCore/ReadModel/ReadModel.swift, Sources/KokoCore/ReadModel/ReadModelLiveInputs.swift, Sources/KokoPlatform/Engine/Engine+ReadModel.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoCore/Eligibility/Eligibility.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoCoreTests/ObservedTests.swift, docs/spec/koko-state.md, docs/spec/parking-and-rescue.md, skills/koko/SKILL.md, e2e/src/oracles/state.ts

**Blocked by:** 05

**Status:** wontfix

**Notes:**

- Blocked by: 05 (schema 7).
- `pendingMove` comes from `effectDispatcher.windowsBeingMoved`, passed through `ReadModelLiveInputs`. It is `null` from the file.
- Why a window can be untracked today, per the analysis:
  - **The eligibility rule** (`Eligibility.swift:55-62`): role `AXWindow`, subrole `AXStandardWindow`, window id not 0, layer 0, at least 100×50, position settable.
  - **Settling** (`:30-43`): a window that fails the rule in its first 5 seconds is never managed afterwards. Chrome and Electron windows often open with odd subroles or sizes.
  - **Partly off every display** (`Observed.swift:167-173`): a newcomer whose centre is on no display but which overlaps one stays untracked on purpose (`parking-and-rescue.md:159`).
  - **The app is not answering** (`Observed.swift:157`).
  - **On another macOS Space:** not in the AX answer.
- The "Magic App" window's centre is (960, 470), inside the Dell. So "partly off" is unlikely, and settling or the eligibility rule is the likely reason. The new field should say which.
- `decide()` produces the reasons. Do not write a second classifier that copies its logic. Reasons: `notEligible(<rule>)`, `settledUnmanaged`, `partlyOffDisplays`, `appNotAnswering`.
- Each `untracked` entry is `{windowID, pid, bundleId, app, reason}`, with no title (koko does not manage these windows, and their titles stay out) and no frame. Like `title`, it is live only.
- Both fields stay out of the revision key: pending moves and untracked windows change on every scan and would break `--if-rev`.
- Skill: "`pendingMove` says a move has not landed yet. A window macOS shows that is missing from `workspaces` is in `untracked`, with its reason."
- The analysis also found that a park that fails is logged and never retried until something triggers a scan (`EffectDispatcher.swift:184-220`, `Engine+Observing.swift:76-98`, `parking-and-rescue.md:101-107`, `:204`, marked untested). Out of scope here: note it, and open a `needs-triage` Issue if Issue 02's log shows it on the Mac.

- [ ] Test first, in `EngineDispatchTests`: a read model taken while a park waits in its app's queue shows `pendingMove: "park"`, and `null` once it lands.
- [ ] Test first, in `ObservedTests`: a window that fails the rule for 5 seconds is reported `settledUnmanaged`; a newcomer centred off every display but overlapping one is reported `partlyOffDisplays`; a window failing the subrole check is reported `notEligible` with its rule.
- [ ] Test first: neither field changes the revision key.
- [ ] Test first: no `untracked` entry carries a title.
- [ ] Spec and skill updated.
- [ ] `cd e2e && bun test && bun run typecheck` pass.
- [ ] The typecheck check and the full suite pass.

E2E: quick, day-02

## Comments

- 2026-11-27: opened from the CLI session review (hidden-window analysis).
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so its feature could be archived.
