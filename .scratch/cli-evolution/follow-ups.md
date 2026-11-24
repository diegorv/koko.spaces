# cli-evolution: follow-ups

Small gaps the reviews left open. Not Issues yet: relay-lite only reads `issues/`, so nothing here runs until it becomes an Issue file.

- [ ] **`send` Engine test covers `--dry-run` and `--if-rev`.** The `send` test in `Tests/KokoPlatformTests/EngineRequestTests.swift` checks neither flag. If the `.send` branch at `Engine+ReadModel.swift:27-30` dropped `isDryRun` or `ifRevision`, no test would catch it. Add a `send --dry-run` case that expects `isDryRun` and no state write, and an `--if-rev` case with a stale revision. Source: Issue 05, `.scratch/cli-evolution/work/05/review-2.md` (optional nit).
- [ ] **`docs/spec/cli.md` documents `--` for every mutation.** `--` ends the options in `MutationFlags.read`, so it works for `switch`, `send`, `zone` and `delete` too, but the spec documents it only for `rename`. Add one line on `--` to the selector section. Source: Issue 06, `.scratch/cli-evolution/work/06/review-2.md` (optional nit).
- [ ] **`docs/spec/koko-state.md` catches up with the CLI.** It still says the CLI cannot change the desk and does not mention the `koko` skill. Source: Issue 10, `.scratch/cli-evolution/work/10/review.md` finding 5 (left for later).
- [ ] **Owner runs `scripts/smoke.sh cli` and `scripts/install.sh`.** Issue 10 added the CLI smoke check and the skill install, but no agent ran them (owner only).
- [ ] **`docs/spec/cli.md` names the core's refusal of a blank bundle id.** The `rule-set` section (around line 356) names only the client's usage error. Add the core's raw-socket refusal and cite its `CommandResolverTests` test. Source: Issue 11, `.scratch/cli-evolution/work/11/review-2.md` (nit).
