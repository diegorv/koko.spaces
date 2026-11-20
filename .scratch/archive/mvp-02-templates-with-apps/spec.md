# Templates with apps

Status: needs-triage

Short on purpose: one slice that runs right after MVP 02 and before the CLI-prerequisites batch and the CLI (roadmap decisions 9b and 9-order), on the main display only. It is MVP 04 Issue 02 ("Save a zone layout as a template"), moved ahead of MVP 03 and extended by the owner's decision D1: a user template also holds which app goes in each zone, per display configuration. The ids D1-D5 name the owner's answers in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/cli-review-2026-11-19/owner-decisions.md`, and "roadmap decision n" names answer n in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/roadmap-review-2026-11-19/owner-decisions.md`; the review behind it, whose item ids (R1, B14…) appear below, is `roadmap-review-brief.md` in that folder (all outside this repository, on the owner's machine). The MVP 01 spec, the glossary, the ADRs and the Swift guidelines (SW-n) apply as they do to MVP 01.

## Problem Statement

The user wants a workspace's apps and zones saved under a name and set up again from it. Today a template is a zone layout only: `Template` is a name and zones, with no app data and no codec (`Sources/KokoCore/Zones/Template.swift`), only the built-in templates exist, and choosing one overwrites the zone layout and creates no members (`WorkspaceState+BuildMode.swift`). Choosing a template with apps cannot rely on MVP 02's matcher to fill its zones either: a window that is already open and tracked never reaches the matcher (`WorkspaceState+Observed.swift`, `WorkspaceState+Membership.swift`).

## Solution

"Save as template" saves the active workspace under a name: the main display's zone layout and the app of each zone's members, per display configuration. Whether it records the current configuration only or every configuration the workspace has is open. Choosing a template with apps from the build-mode picker makes the active workspace the template. Windows of its apps already open in this workspace go into their zones, apps with no open window become missing members under the workspace's closed-app policy, and members the template does not hold leave. A listed app whose window is open in another workspace is left there and reported, until MVP 04 lets that window be shared.

## User Stories

1. As the user, I want "Save as template" to save the zone layout and which app goes in each zone, per display configuration, so that I can set up a workspace from it. [UX-8] [D1]
2. As the user, I want choosing a template with apps to make the workspace that template, placing windows of its apps already open here into their zones, so that one choice sets the workspace up. [roadmap decision 4b]
3. As the user, I want a template's apps with no open window handled by the workspace's closed-app policy, offered in the HUD under show and launched under reopen, so that applying a template behaves like entering the workspace. [roadmap decision 1]
4. As the user, I want a listed app whose window is open in another workspace left where it is and named to me, with its zone left empty, so that applying a template never takes a window from another workspace behind my back. [roadmap decision 3-interim]
5. As the user, I want a template applied on a display configuration it has no entry for to use the main display's entry, so that a template still works on a setup it was not saved on. [roadmap decision 4a]

## Implementation Decisions

- A user template holds entries per display configuration (`DisplayConfigurationID`, the exact set of display ids): each entry is the main display's zone layout and, for each zone, the app of its members (bundle id, and a title when MVP 02's fingerprint has one) (D1). Which configurations Save writes is an open question below. Zones are keyed by ordinal, because zone ids are minted fresh on every copy (`ZoneLayout(copying:)`). The built-in templates stay zone layouts.
- User templates live in a settings file separate from the runtime state, with its own `schemaVersion` and `.bad` handling (SW-34, SW-35). This slice creates that file; mvp-05-polish #01's hotkey bindings join it later. The bar's `barTopInset` moves into it (ADR-0009): read from the settings file, and from the `defaults` key when the file has no value, so the owner's 54 survives the move.
- Choosing a template with apps replaces the workspace's contents (roadmap decision 4b): the zone layout is copied as with built-in templates (UX-8), and members the template does not hold leave the workspace. The owner marked this destructive (roadmap decision 4b); no Claude Code `ask` rule applies to it (roadmap decision 11).
- A listed app's window already open in this workspace is placed in its zone through mvp-02-apps-come-back #05's place event, not through the matcher (roadmap review R1, R2).
- A listed app with no open window becomes a missing member in its zone (MVP 02's encoding) and follows the workspace's closed-app policy: under show it is offered in the missing-apps HUD, under reopen it is launched, through mvp-02-apps-come-back #04 (the launch planner and the offer effect), #10 (placing the launched window), #11 (the Engine launch) and #12 (the HUD with Open) (roadmap decision 1). A window that opens later fills it through MVP 02's matcher.
- A listed app whose window is a member of another workspace: the window stays there, the zone stays empty, and koko reports which app is in another workspace (roadmap decision 3-interim). Once mvp-04-edit-and-share #03 (shared windows) exists, applying shares that window instead (roadmap decision 3).
- On a display configuration the template has no entry for, the main display's entry is used, and apps of the other displays become missing members (roadmap decision 4a). Before MVP 03 only the main display holds members, so this slice saves and applies the main display alone.
- This slice does not wait for the zone layout editor (mvp-04-edit-and-share #01) (roadmap decision 4c).
- Through the CLI, the same apply launches nothing, whatever the policy (D2; roadmap decision 2); that is the CLI's concern (`.scratch/archive/cli-control/spec.md`).

## Testing Decisions

- The seams stay those of MVP 01: reducer tests with invariants after every step, and the build-mode panel model. Tests assert what the user would see (state, effects, view models), never private helpers.
- The settings file gets codec tests: a round trip, its own `schemaVersion`, and an undecodable file kept aside as `.bad`. The inset gets a test that a file without it falls back to the `defaults` value, then to 0.
- Prior art: MVP 01's built-in template, build-mode and codec tests; MVP 02's missing-member, HUD and launch tests.

## Out of Scope

Displays other than the main one (MVP 03); sharing a window between workspaces (mvp-04-edit-and-share #03); the zone layout editor (mvp-04-edit-and-share #01); CLI commands to save or apply a template (cli-control).

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | [Save a workspace as a template with its apps, and apply it](issues/01-save-and-apply-a-template-with-apps.md) | none |

## Release gate

This slice is released when the human has worked through this list on an installed build and the main session has recorded the result as a feature-level Log line in the ledger. No Issue lists these items.

1. Save a workspace with apps in its zones as a template and choose it in another workspace: open windows of those apps in that workspace land in their zones, the other members leave, and the apps with no open window are offered in the HUD (show) or launched (reopen).
2. Choose a template while one of its apps has its window in a third workspace: the window stays there, its zone stays empty, and koko names the app.

## Open questions

- Does Save record only the current display configuration, or every configuration the workspace has an arrangement for (review A6, Part D question 5)? D1 sets the data shape (per display configuration), not this.
- Does the build-mode picker ask before replacing a workspace that has members (roadmap decision 4b marks it destructive; decision 11 rules out only a Claude Code `ask` rule)?
- Under the forget policy, what happens to a listed app with no open window? Roadmap decision 1 names show and reopen only.
- Where do the windows of the members that leave go (roadmap decision 4b)? Until MVP 04, every tracked window is a member of exactly one workspace.
- How is a listed app in another workspace reported (roadmap decision 3-interim): the HUD, or another surface?
- When the template has entries for several display configurations and none matches, which one is "the main display's entry" (roadmap decision 4a)?
- Does choosing a template also write the workspace's arrangements for the template's other display configurations, or only the current one? Today `chooseTemplate` acts on the current configuration only (review B14, Ev3's 02c).

## Further Notes

- The ticket list is a sketch for triage. Whether Issue 01 is split, for example into a zone-layout template with the settings file and a template that holds apps (review B14), is decided at this slice's triage (roadmap decision 12).
- Cross-feature prerequisites are written on `**Also needs (other feature):**` lines, which relay-lite does not read; the main session gates them by hand.
- The build-mode template button sends `chooseTemplate` without the trust check that the panel's own Delete button and the menu's rows make (`Sources/KokoSpaces/BuildModePanelView.swift`, `StatusMenuModel.canSwitch`); the review noted it as a small UI bug. Whether this slice fixes it is for triage.
