# 02: Decide how an app with windows in several workspaces gets a rule

**What to build:** Decide, with the owner, what the save writes for an app whose windows are in more than one workspace, such as one Chrome window in workspace 1 and another in workspace 3. Issue 01 writes no rule for such an app, so its new windows open wherever they appear. The owner may want two windows of one app to live in two workspaces and still have new windows go somewhere chosen.

**Blocked by:** 01

**Status:** needs-triage

**Notes:**

- Today two windows of one app can already be members of two workspaces: membership is per window. What is per app is the rule: `AppRule` is one bundle id and one workspace number (`Sources/KokoCore/Settings/AppRule.swift`), and a rule wins over a seat.
- Options to put to the owner, none chosen yet:
  - Keep "no rule" (Issue 01's behaviour).
  - The workspace holding most of the app's windows gets the rule (a tie: no rule).
  - The workspace of the window focused most recently gets the rule.
  - A rule that matches a window by title as well as by app, so each workspace can have its own Chrome rule (a bigger change: a new rule shape in `settings.json`, the Apps page and `koko rule-set`).
  - Seats instead of a rule: seat the app in a zone of each workspace (the save could write seats), and leave the rule out.
- Read first: the app rule and seat sections of `docs/spec/windows-come-and-go.md` and `GLOSSARY.md` (Seat, App rule).
- Not ready for an agent until the owner picks an option; then rewrite this Issue with the choice and its tests.

## Comments

- 2026-11-29: opened while settling arrangement-app-rules Issue 01. The owner chose "no rule" for a split app for now and asked to revisit it: "talvez eu queira ter duas janelas do mesmo app em workspaces diferentes".
