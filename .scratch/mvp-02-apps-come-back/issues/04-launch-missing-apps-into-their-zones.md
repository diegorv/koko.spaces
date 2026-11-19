# 04: Launch missing apps into their zones

**What to build:** on entering a workspace with missing apps under the show policy, a discreet HUD such as "Chrome and Slack missing — Open" fades after a few seconds, and clicking Open launches the apps and fits their windows into their zones. Under the reopen policy, they launch by themselves on entering.

- Launching is a pure planner in the core: one `launch(BundleID)` effect per app and a pending claim per member. New events: `launchFinished`, `zoneFilled(from:)`.
- The platform launches with `activates = false`. It waits for the window through an AX observer, with polling as a fallback, applies a settle delay (starting at 0.35 s), places the window, re-checks once, and gives up after about 20 s.
- A second request while one is running queues and is never refused.
- A window of an app koko launched for a member fills that member even without a title match.

**Blocked by:** 02
**Also needs (other feature):** mvp-01-hardening #06 done; the owner's E17 choice between B (the platform places the window) and C (the core decides, every move an Effect), including whether a claim is persisted (plan Q2); the answer to whether a HUD effect may share a batch with a switch's effects (plan Q4; today `Effect.swift` says "An announcement stands alone"). Both are decided after #06 reports (roadmap decision 8). Lines 6 and 15 are rewritten to the chosen option before this Issue leaves needs-triage.

**Status:** needs-triage

- [ ] Reducer tests: entering a workspace with two missing apps under show returns one HUD effect with an Open action, and under reopen returns two launch effects with claims.
- [ ] A reducer test: a new window of a claimed app fills the claimed member and is restored to its placement.
- [ ] Engine tests with a fake launcher and an injected clock: the settle delay, the single re-check, the give-up after about 20 s, and a second request queued behind the first.
- [ ] The typecheck check and the full suite pass.

## Comments
