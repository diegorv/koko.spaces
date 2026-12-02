# Classification: group t (`.scratch/archived/mvp-02-templates-with-apps/`)

“Today” and the classifications below refer to the November 20, 2026 triage. The current build-mode spec documents what shipped, including saved zone layouts. [Saving the zones as your own template](../../spec/build-mode-and-templates.md#saving-the-zones-as-your-own-template).

The [archived spec](../../../.scratch/archived/mvp-02-templates-with-apps/spec.md) has one [issue](../../../.scratch/archived/mvp-02-templates-with-apps/issues/01-save-and-apply-a-template-with-apps.md) covering all five user stories. It is heavily bundled, so it is split below into a core part and four extra parts (01a to 01e). The spec also holds two requirements the Issue does not cover: the `barTopInset` move (Implementation Decisions) and the template-button trust-check bug (Further Notes). Both are classified on their own.

The archived spec attributes decisions 1, 3-interim, 4a, 4b, 9b and 11 to the November 19 roadmap review, and D1 (“B-lite”) to the CLI review. Both sets of owner notes were kept outside the repository. The owner wanted a preset an agent could apply, with the UI as its first consumer.

---

### mvp-02-templates-with-apps / 01-save-and-apply-a-template-with-apps.md (01a, core): save a workspace's zones and apps under a name, and apply it

Class: `discuss` (bundled: the extra parts are 01b to 01e below)
What the user gets: "Save as template" in the build-mode panel stores the current zone layout plus which app sits in each zone. Picking that template later, in a fresh workspace for example, sets up the zones, puts windows of those apps that are already open in this workspace into their zones, and leaves the other zones waiting for their apps (HUD under show, launched under reopen).
Today (as-built): only the seven built-in templates exist. Choosing one replaces the zone layout and re-snaps zoned windows by overlap. It creates no members and holds no app data ([build-mode-and-templates.md, "Choosing a template"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#choosing-a-template) and ["Not covered"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#not-covered): "Saving a layout as your own template... Only the seven built-in templates exist").
Cost signals: a new persisted settings file with its own `schemaVersion` and `.bad` handling (SW-34/35); a new template model with zones keyed by ordinal and an app per zone; a new reducer path for "apply" that turns template apps into members and missing members; a "Save as template" action plus a name prompt in the panel. It hard-depends on most of mvp-02-apps-come-back (see "Depends on"). Reducer-testable. The launch path needs Engine tests.
Why this class: this is the one piece of the slice that changes an everyday experience: rebuilding a known setup ("code: editor left, terminal right") in one click instead of dragging each window. The owner chose it explicitly (D1, decision 9b) and moved it ahead of MVP 03. Once MVP 02 provides missing members and the place event, the save and apply core is proportionate. Most of the cost sits in the extras below, not here.
Simpler alternative: apply a template with apps only to an empty workspace (the new-workspace flow with ⌃⌥⌘N, or a workspace with no members). Then "members the template does not hold leave" (decision 4b), "where do their windows go" and "should the picker ask before replacing" all disappear. On a workspace that has members, pick the zones only, as built-in templates do today. Ship the show policy first, and let reopen come for free once #04/#11 exist.
Depends on: mvp-02-apps-come-back #01 (missing members), #05 (place event for already-open windows), #02 (a later window fills a waiting zone); #04, #10, #11, #12 for the HUD and launch behaviour; #08 if titles are stored.
Reviewer note: I kept `discuss` because the owner asked for this feature (D1, 9b), but the everyday case for it is weaker than stated here. Once apps-come-back ships, a workspace already keeps its apps across quits and relaunches. So a template only helps when the user creates new workspaces of the same shape often, or for the CLI preset. Two facts cut its value further on apply. First, see the note on 01c: running apps live in other workspaces, so their zones stay empty. Second, Issue 02's matcher fills a missing member only on the same bundle id and the same exact non-empty title. A template member stored by bundle id (no title, or a title that will not recur) is therefore filled only by a launch claim, not by "a later window", and the #02 dependency above does less than it says. A cheaper first step exists, named in the spec's Further Notes (review B14): a zone-layout-only user template plus the settings file, with apps added later once the CLI needs presets. Ask the owner how often he really creates a workspace from scratch.

### mvp-02-templates-with-apps / 01 (01b, extra): entries per display configuration, and the fallback to the main display's entry (story 5, decision 4a)

Class: `too complex` (for this slice)
What the user gets: a template that remembers a different arrangement per monitor setup and, on a setup it has never seen, falls back to "the main display's entry".
Today (as-built): one zone layout per workspace per display configuration, main display only. Choosing a template writes the current configuration only ([build-mode-and-templates.md, "Choosing a template"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#choosing-a-template); [displays.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#display-configurations-and-one-arrangement-per-configuration)).
Cost signals: the data is keyed by `DisplayConfigurationID`. Three open questions hang on it: which configurations Save records, which entry counts as "the main display's" when none matches, and whether apply writes the other configurations too. Testing needs multi-configuration fixtures. The spec itself says "before MVP 03 only the main display holds members, so this slice saves and applies the main display alone". The keying therefore buys nothing until MVP 03.
Why this class: with only the main display managed, a template with one entry behaves the same for the user on every setup, and the fallback is automatic. Per-configuration entries are speculative data shape (CLAUDE.md "nothing speculative"), and they generate three of the seven open questions. Real value appears only with MVP 03, and the shape can be migrated then through the settings file's `schemaVersion`.
Simpler alternative: a template holds one zone layout plus apps per zone, with no configuration key, applied to the main display on any setup. Add per-configuration entries at MVP 03 with a schema bump.
Depends on: MVP 03 (multi-display) for any value.

### mvp-02-templates-with-apps / 01 (01c, extra): a listed app whose window is in another workspace stays there and is reported (story 4, decision 3-interim)

Class: split. Leaving the window where it is: `discuss`, as the cheap default. The report surface: `corner case`.
What the user gets: applying a template never steals a window from another workspace. That zone stays empty, and koko says which app is elsewhere.
Today (as-built): every tracked window is a member of exactly one workspace. Nothing moves windows between workspaces except send (⌃⌥⌘⇧1–9) and the ⌘Tab/Dock bring-in in build mode ([send-and-hotkeys.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#the-bindings-table), [switching-and-show-all.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/switching-and-show-all.md?plain=1#L117-L123)).
Cost signals: a lookup across workspaces for the app's windows. The report needs a surface, and the spec leaves it open: the HUD or another one. It is an interim behaviour, to be replaced by sharing (mvp-04-edit-and-share #03, decision 3). The open question "with several windows of the app, which one counts?" is unstated.
Why this class: it will happen fairly often for multi-window apps (browser, terminal), so the "don't steal" rule has to exist, and it costs almost nothing: skip the window. A dedicated report UI for an interim rule that sharing will replace is extra surface for little gain. The user sees the empty zone right away and can send the window over.
Simpler alternative: leave the window, leave the zone empty, and log it, or list it as a line in the missing-apps HUD if one shows anyway. No new surface.
Depends on: 01a; mvp-04-edit-and-share #03 replaces it later.
Reviewer note: the send hotkey in "Today" was given as ⌃⌥⇧N and is now corrected to ⌃⌥⌘⇧1–9 ([send-and-hotkeys.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#the-bindings-table)). On the class: this is not an edge in the flow 01a recommends. Every tracked window already belongs to some workspace. So when a template is applied to a fresh or empty workspace, each listed app that is running (editor, terminal, browser) has its windows somewhere else, and its zone stays empty. Only apps that are not running become missing members. The "don't steal" rule is still right and cheap. But expect most zones to stay empty on apply, and expect the user to bring windows in with ⌘Tab and a drag, as they do today. The report surface stays `corner case`.

### mvp-02-templates-with-apps / 01 (01d, extra): replace semantics: members the template does not hold leave the workspace (decision 4b)

Class: `too complex` as written (simpler alternative exists)
What the user gets: applying a template to a workspace that already has windows makes it exactly the template, and the other windows are removed from it.
Today (as-built): choosing a built-in template never changes membership. Windows keep their workspace and only move zones ([build-mode-and-templates.md, "Choosing a template"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#choosing-a-template)).
Cost signals: the spec's own open questions show the gaps. Where do the leaving windows go, given that every tracked window must belong to exactly one workspace (an invariant)? Should the picker ask first (owner: destructive, but no Claude `ask` rule)? Undo is not available. Any answer to "where do they go" adds rules: back to an untracked state, to a fallback workspace, or parked somewhere.
Why this class: the owner chose "replace", but the design hole (a window with no workspace breaks an invariant every reducer test checks) makes this the riskiest part of the slice. It exists mainly for the "re-apply over a populated workspace" case, while the everyday flow is to set up a new workspace from a template.
Simpler alternative: no removal. Either (a) apply only to an empty workspace, or (b) "merge": members not in the template stay as they are (zoned windows re-snap by overlap, as with built-in templates), and template apps are added. Ask the owner whether (b) is acceptable, since it softens decision 4b.
Depends on: 01a.

### mvp-02-templates-with-apps / 01 (01e, extra): closed-app policy on apply (story 3, decision 1), including the unanswered forget case

Class: `discuss` (folds into 01a). The forget-policy question is `corner case`.
What the user gets: apps with no open window behave as they do on entering the workspace: offered in the HUD under show, launched under reopen.
Today (as-built): an app that quits is forgotten in every workspace. The closed-app policy is stored but never read, and no HUD or relaunch exists ([windows-come-and-go.md, "An app that quits: every window is forgotten"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#an-app-that-quits-every-window-is-forgotten) and ["Not covered"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#not-covered)).
Cost signals: no new machinery if apps-come-back #04/#10/#11/#12 ship. It reuses the entering-a-workspace path, and the tests mirror MVP 02's.
Why this class: reusing the entering-a-workspace behaviour is the cheapest consistent choice. The forget case has an obvious answer that needs no discussion: under forget, a listed app with no open window gets no member, so its zone stays empty. Nobody stores a template with apps in a forget workspace often.
Simpler alternative: missing members only, whatever the policy. The existing entering-a-workspace logic then offers or launches them on the next entry. This avoids a separate apply-time launch path.
Reviewer note: a template is applied in build mode, to the workspace that is already active. So "on the next entry" means nothing is offered until the user switches away and comes back. That delay is acceptable for a personal tool, but the owner should know about it before choosing this over an apply-time offer.
Depends on: mvp-02-apps-come-back #01, #04, #10, #11, #12.

### mvp-02-templates-with-apps / spec Implementation Decisions: move `barTopInset` from `defaults` into the new settings file (ADR-0009)

Class: `corner case` (drop or postpone)
What the user gets: nothing visible. The bar inset of 54 keeps working, now read from a different file with a fallback to `defaults`.
Today (as-built): `defaults write dev.diegorv.koko-spaces barTopInset 54` works, is read once at launch and was hand-checked by the owner ([bar-bridge.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#the-top-inset), the top inset behaviour).
Cost signals: a migration path with two sources and a fallback order (file, then `defaults`, then 0), one more test, and a change to something that works and was hand-checked. The Issue does not mention it, so it is a spec requirement with no Issue.
Why this class: it is housekeeping with no user value and some regression risk on a setting the owner relies on daily. It belongs to whichever slice first needs a settings UI (mvp-05-polish), not to a templates slice.
Simpler alternative: leave `barTopInset` in `defaults`. The settings file holds only user templates for now.
Depends on: the settings file created in 01a.

### mvp-02-templates-with-apps / spec Further Notes: the build-mode template button skips the trust check

Class: `corner case`
What the user gets: template buttons disabled while koko lacks the Accessibility permission, as the menu's actions already are.
Today (as-built): with the permission revoked in build mode, the template buttons stay enabled. A click changes the zones and records windows at frames they never reach. ([build-mode-and-templates.md, "Build mode while koko lacks the Accessibility permission"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#build-mode-while-koko-lacks-the-accessibility-permission), tagged `corner case`, `untested`. Also listed under ["Open points"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#open-points).)
Cost signals: tiny. One `isTrusted` condition on the button, the same as the Delete button and `StatusMenuModel.canSwitch`.
Why this class: permission revoked in the middle of build mode is rare, and the effect is visible and recoverable: re-pick the template once trust returns. It is a one-line fix, though. Do it in passing if this slice touches `BuildModePanelView`, and don't discuss it.
Simpler alternative: none needed. It is already the simple fix.
Depends on: none.

---

## How this slice depends on mvp-02-apps-come-back

The [archived apps-come-back proposal](../../../.scratch/archived/mvp-02-apps-come-back/spec.md#solution) starts with a zone that remembers its app. An app that quits leaves a missing member, and the next matching window fills it. Entering a workspace with missing apps shows a HUD (or relaunches under reopen). Build mode gets a "+" per zone to open or place an app. Windows are re-matched by fingerprint after a restart.

Templates-with-apps is close to "apps-come-back's '+' per zone, recorded and replayed". It has no machinery of its own for the hard parts:

- **Hard prerequisites for any value:** #01 (missing members encoding), #05 (place event, because the matcher never sees already-tracked windows), #02 (a later window fills a waiting zone).
- **Prerequisites for the policy behaviour (story 3):** #04 (launch planner and offer effect), #10 (placing a launched window), #11 (Engine launch), #12 (HUD with Open).
- **Optional:** #08 (fingerprint titles), only if templates store a title per zone.
- **Overlap to watch:** apps-come-back #13/#14 ("+" with a running window or an app in build mode) already let the user fill a zone with an app by hand. Templates add naming, saving and replaying a set of those choices. If #13/#14 slip, the template apply path is the only way to create a member by app from the UI, and its scope grows.

The Issue says "Blocked by: none" but lists all of the above on an "Also needs (other feature)" line, which relay-lite does not read. In practice this slice cannot start until apps-come-back is released.

## Group summary

| Class | Units |
|---|---|
| `discuss` | 01a (save and apply core); 01e (closed-app policy, folds into 01a); 01c's "leave the window" rule (cheap default) |
| `corner case` | `barTopInset` move; template-button trust check; 01c report surface; 01e forget-policy question |
| `too complex` | 01b (per display configuration entries plus fallback, before MVP 03); 01d (replace semantics with leaving members) |
| `already covered` | none |

Discuss first:

1. **01a with the simpler scope:** one entry (no configuration key), applied to an empty or new workspace, missing members handled by the existing entering-a-workspace logic. This makes the slice small and removes about five of the seven open questions.
2. **01d replace vs merge:** the one place where the simpler version softens an owner decision (4b). Ask the owner directly whether "apply only to empty, or merge" is acceptable.
3. **Sequencing against apps-come-back #13/#14:** whether templates are worth a slice of their own, or whether "+" per zone covers most of the need until the CLI wants presets.
