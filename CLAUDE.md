## Building and testing

Pass `-j 4` to every `swift build` and `swift test` you run, for example `swift test -j 4 --filter ActivatedTests`. By default SwiftPM spawns one compile job per core, and with several agents building at once that leaves the Mac unusable; four jobs per build leaves room for the rest of the machine.

## Agent skills

### Issue tracker

Issues and specs live as markdown files under `.scratch/<feature>/` in this repo. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default triage roles, each label string equal to its role name (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
