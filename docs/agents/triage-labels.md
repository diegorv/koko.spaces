# Triage Labels

When a skill asks for a triage role, start the Issue's status line in column 0 with the literal `**Status:**`, then a space and the matching label. See the [Issue template](issue-tracker.md#create-or-fetch-an-issue).

| Label | Meaning |
| --- | --- |
| `needs-triage` | The maintainer needs to evaluate the issue. |
| `needs-info` | The reporter needs to provide more information. |
| `ready-for-agent` | The issue is fully specified and ready for an AFK agent. |
| `ready-for-human` | The issue needs human implementation, a hands-on check, or the owner’s post-merge E2E sign-off. See the [issue tracker](issue-tracker.md) for sign-off criteria. |
| `wontfix` | The maintainer has decided to leave the issue unimplemented. |
