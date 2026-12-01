# 16. A waiting place beats an app rule, inside a new process's restore burst

Status: accepted, 2026-11-30. Amends the app rule's precedence ([ADR-0011](0011-a-workspace-may-prefer-a-display.md), `docs/spec/windows-come-and-go.md` "A ruled app's new window opens in its workspace"). Reverses the old plan's Q5 (exact title only) and Q2(b) (an app restarted while koko was stopped loses its records), `.scratch/archived/mvp-02-apps-come-back/issues/02-new-window-fills-its-waiting-zone.md` and `03-relaunch-re-matches-instead-of-forgetting.md`.

## Context

A new window is routed today by an app rule first, then a seat, then joins the workspace shown where it opened (`WorkspaceState+Observed.swift:322-343`). The owner's rules (Chrome→1, Claude→3 and others, none with `switch`) send every new window of the app to one workspace. After a reboot with koko started first, or after a ⌘Q and reopen, Chrome's restored windows are new windows: the rule would put all of them in workspace 1, whatever workspaces they came from. With Chrome started first they are in the launch observation, where no rule applies (the rules are sent after `.launched`, `Engine+Launch.swift:31-37`) and they join where they opened.

The apps-come-back feature (`.scratch/apps-come-back/spec.md`) keeps a waiting place for each window whose process ended (ADR-0015). Its value depends on how a returning window is matched and how that ranks against the rule.

The old plan filled a place only on an exact title (Q5). The probes showed that this fills almost nothing:
- Chrome and the terminals change their titles;
- kitty's title is one character and Slack's is empty.

Filling by app with no gate brings back what made the owner close arrangement-app-rules Issue 02 as wontfix on 2026-11-30: a ⌘N or a torn-off tab pulled away from the workspace the owner is in.

## Decision

- **Who fills.** A window fills a waiting place of its app only when its process differs from the one that left the place and is inside its restore burst. The burst is the first 60 s after koko first sees a new window of the process (owner, 2026-12-01: after a reboot under load WhatsApp answered more than a minute before its first window), provided that first window comes less than 3 min after koko first saw the process answer, extended while new windows arrive less than 10 s apart, and it never reopens. It does not end while a window of the process that filled a place in it is still tracked, until that place's validity before the fill passes, and it ends no earlier than 10 s after the last such window goes (owner, 2026-12-01; Issue 06): Chrome's profile picker waits for a click before Chrome restores its windows. At launch a running process with a window starts its burst then, unless one of its window records re-matched by live binding: koko knew that one before the relaunch, and it gets none. A window first seen with the mouse button down is a torn-off tab and never fills. The place must be valid: 10 min after the quit, or after the launch observation for a place known at launch. For a place already on disk when koko starts, that launch rule was the spec's assumption, and the owner confirmed it on 2026-12-01 (`.scratch/apps-come-back/spec.md`, "Assumed").
- **Order.** The fill runs first in routing: place, then app rule, then seat, then join where it opened.
  - The fill is not gated on a settled observation, as rules and seats are.
  - It never goes through the rule's path, so a `switch` rule switches no display for a filled window.
  - The rule routes the windows left over: windows beyond the places, windows after the burst, and every window of the running process.
- **Match.** Among one observation's candidates, by tiers: frame within 8 pt, same size, exact title, lowest member id. Taken greedily. A window is a candidate only on the first observation that would join it, and is never moved later, except once by the extended give-back (owner, 2026-12-01, option (a); Issue 06): when a filled window goes inside its process's burst while the process runs and it is still the place's member, the place comes back as it was before the fill, and one window of that process that joined elsewhere in the burst without a place, still in the workspace it joined, moves into it by frame, then size, then one that arrived at most 10 s before the place came back, then lowest window key (owner, 2026-12-01: Chrome restored its window 31 pt narrower than the zone as it closed the picker).
- **Restarted while stopped.** An app restarted while koko was stopped, in the same boot, has its records turned into waiting places at launch and fills them (reverses Q2(b)).

## Consequences

- **After a restart, a ruled app's restored windows go back to their own workspaces and zones** instead of all to the rule's workspace. This holds after a reboot, a logout, a ⌘Q, a crash or an update relaunch, and in both start orders, since at launch the rules are not loaded yet and later they come after the fill. The owner's three-Chrome desk survives a reboot without a rule per window.
- **The rule still decides everything else for its app:**
  - a ⌘N or a torn-off tab after the burst; a torn-off tab at any time;
  - extra windows a restore brings beyond its places;
  - windows of a process whose burst has ended;
  - every window once its places have expired.
- **A `switch` rule no longer switches for a returning window that fills a place.** It does for the extras.
- **A hidden place's window is parked, as a quiet rule's is,** and the HUD line names its workspace. A later activation of that app can bring the desk to it (`WorkspaceState+Activated.swift:52-58`), as it can for a quiet rule today, except within 10 s of koko parking the window on its arrival: the activation guard (owner, 2026-12-01; `activationGuardSeconds` in `settings.json`) ignores that activation, for a quiet rule's newcomer as for a fill (spec, "Activation guard").
- **The burst is a guess** (60 s, 10 s by default, the `settings.json` keys `restoreBurstSeconds` and `restoreBurstGapSeconds`, with no Settings window row; owner, 2026-12-01). A restore slower than that routes as today, and a ⌘N inside a burst can fill a place still waiting. The burst starts at a process's first window, if it comes less than 3 min after koko first saw the process (`restoreBurstStartSeconds`, 180): an app that starts with no window and whose first window the owner opens in that time fills its place, possibly in a hidden workspace (owner, 2026-12-01).
- **Chrome's profile picker may take a place** a restored window needed, whenever Chrome shows it while koko runs: the 2026-12-01 probe found the 1024 × 822 window managed, waiting for a click, with Chrome restoring its windows only after it. The owner chose the extended give-back over the tie-hold (spec, "Give-back"): the picker gives the place back when it goes, and the restored window fills it or moves into it.
- **The glossary's App rule entry gains the precedence.** `docs/spec/windows-come-and-go.md` gains the order "place, rule, seat, join".
