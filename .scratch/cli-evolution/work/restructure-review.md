# cli-evolution: restructure review

The plan goes from 11 Issues to 7 and from 17 owner decisions to 3. Every user story still has a command. Each Issue merges alone and is test-first. Code claims were checked against main at c61e160.

Two facts have changed since the plan was written:

- daily-workflow-gaps Issue 19 has merged too (41216c2, ledger line 108). No work in flight conflicts with this feature. The only open Issue nearby is MVP 03 Issue 17 (a hand check and spec pass, ready-for-human).
- Line numbers have drifted more than the plan says. For example, `cycleVariant` has moved from `WorkspaceState+Variants.swift:92` to `:120`, and the `.switchTo` matches in `RandomSequenceTests.swift` are now at `:194` and `:490`.

## 1. Recommended issue list

| New # | Title | Merged from | Blocked by | Scope |
|---|---|---|---|---|
| 01 | koko ping answers over a per-user socket | 01 | none | POSIX socket (0700 folder, 0600 file, peer uid check), the blocking client, the hand-written parser, the wire types, a frozen `ping` reply, exit 69, ADR-0013, a stub `docs/spec/cli.md` |
| 02 | koko state reads the live desk with a revision | 02 (read and revision half), 03 | 01 | A lazy revision on the Engine, read model schema 6, `state` served from the main actor, the file fallback, the docs for `koko state` |
| 03 | koko switch, the first mutation, with --dry-run and --if-rev | 02 (perform half), 04 | 02 | `Engine.perform` on the same stream, the refusal order, dry run on a copy, `CommandErrorCode`, `CommandResolver` (busy, workspace selector, display selector), `switch`, `--json`, one `RandomEngineRun` input |
| 04 | koko send and koko zone move the front window or a window by key | 05, 09 | 03 | The front-window forms on existing events. `sendWindow` (shown or parked window) and `putWindowInZone` (the window's workspace must be shown), with no focus. One move helper shared with `sendFrontWindow` |
| 05 | koko new, rename, delete and show-all manage workspaces | 06, 07 | 03 | Three commands on existing events, plus `createWorkspace(name:on:)`. The reply's `workspace` comes from a resolver-side copy |
| 06 | koko template and koko variant rearrange a display without build mode | 08 | 03 | `applyTemplate` and `applyVariant` with no build-display guard. Refused during show all and on an empty display. Names resolved case-insensitively, with choices |
| 07 | A Claude Code skill teaches agents the koko loop | 10 | 04, 05, 06 | `skills/koko/SKILL.md`, a copy into the bundle, a link from install.sh, a Skill section in cli.md |

04, 05 and 06 all edit `Event.swift`, `RandomEvents.swift`, `RandomSequenceTests.swift`, the parser and the resolver, so they run one at a time. The old issues/11 becomes the spec's `## Release gate` (see 5).

**Fallback split for new 03.** New 03 is the largest slice. If the build grows too big, split it at this line:

- 03a: `perform`, `CommandErrorCode`, the refusal order, and the ordering and dry-run tests, using a stub resolver.
- 03b: `switch`'s selectors, parser flags, `--json` output and docs.

Try one Issue first.

## 2. Old -> new mapping

| Old | New | What happens to it |
|---|---|---|
| 01 ping and socket | 01 | Slimmed: the version warning, `--version`, protocol negotiation, the CommandPeer type and the dictated thread design are cut |
| 02 Engine request path | 02 + 03 | The revision goes to 02, built lazily. `perform` goes to 03, with no generics, no `refine` and no `messages` |
| 03 live state | 02 | Kept almost whole. `--offline`, the top-level `pid` and `revision` on ping are cut |
| 04 switch | 03 | `Event.switchTo(display:)`, display ordinals and the fourth busy case are cut |
| 05 send/zone (front window) | 04 | Merged with 09. Their refactor of Send/Zone and their parser branches are the same code |
| 06 rename/delete/show-all | 05 | The destination line and the `DeleteConfirmationModel` init are cut |
| 07 new | 05 | `refine` is replaced by a resolver-side copy. The nil/GONE display fallback is cut |
| 08 template/variant | 06 | `koko templates`, the fourth busy case and the zone-ids message are cut |
| 09 send/zone by key | 04 | Kept, including parked windows. The reply's display rule is simplified |
| 10 skill | 07 | `scripts/smoke/cli.py`, the final cli.md pass and the index column are cut |
| 11 owner check | spec `## Release gate` | Becomes about 10 items, each tagged with its earliest runnable Issue |

## 3. Owner decisions

Three are kept. Each Issue is written on the default.

- **K1. May CLI commands skip the name prompt and build mode, while the hotkeys keep them (UX-10, UX-11)?** This means `koko new` creates the named workspace directly, and `koko template` and `koko variant` apply outside build mode. (New 05, 06.) *Default: yes.* ⌃⌥⌘L (`cycleVariant`) already applies a variant outside build mode. `new` and `template` have no hotkey precedent. If the answer is no, `new` is deferred and `template` refuses outside build mode.
- **K2. Is `koko save` left out, although roadmap decision 9-order says the CLI is "born with save"?** (No Issue.) *Default: left out.* Templates are zones only and the preset is a variant's live seats, so "save" would only mean "save a zone layout". It can be a follow-up if daily use asks for it.
- **K3. Does `koko zone <n> --window <key>` record the app's seat, as ⌃⌥⌘F-n does?** (New 04.) *Default: yes.* Without the seat, an agent cannot build a variant preset. If the answer is no, it passes `recordsSeat: false`. The OQ-12 line in `open-questions.md` is written as the owner's answer once he confirms.

| Old decision | Disposition | Why |
|---|---|---|
| 1 Which display without --display | Settled fact | ADR-0010 plus the owner's answer. `targetDisplay` implements it. The Contract's Display selector says it; add "(ADR-0010)" |
| 2 state falls back to state.json | Implementation decision | Keeps today's behaviour, which kk.py depends on, and repeats the Contract. `--offline` is cut |
| 3 What the revision counts | Implementation decision | Repeats the Contract's Revision paragraph, which is rewritten for the lazy key (see 4, item 1) |
| 4 Busy refuses or queues | Implementation decision | The real alternative was acting through, as the hotkey does: `switchDesk` sets `namePrompt = nil`. Busy line: "Never queued, and never closes a prompt the owner is typing in." The fourth case is cut |
| 5 switch to a workspace shown elsewhere | Settled fact | ADR-0010 plus the owner's answer. `switchDesk` already moves focus only. Keep the `focusOnly` bullet with "(ADR-0010)" |
| 6 Exit-code map | Settled fact | The Contract table is the contract, shrunk by `protocol_mismatch`, `path_too_long` and `shutting_down` |
| 7 new skips the prompt | Merged into K1 | |
| 8 variant is the preset; template needs no --yes | Settled fact (build-mode half into K1) | The Premises row (preset = variant seats) and roadmap decision 11 (only delete needs --yes) |
| 9 zone --window records a seat | Kept as K3 | The seat persists in settings and steers future windows (Issue 18). Each change to OQ-12 so far was an owner revision |
| 10 --window moves no focus | Implementation decision | User story 8 ("without taking the keyboard") and the Focus bullet already say it |
| 11 Workspace selector grammar | Implementation decision | A parser detail. The Contract repeats it |
| 12 Transport | Implementation decision | The archived spec (`archive/cli-control/spec.md:27`) fixed the socket, the modes and the peer check. Cite it for those only, because its protocol-in-every-message rule is cut. ADR-0013 records the rest |
| 13 Hand-written parser | Settled fact | SW-8's Why says "zero dependencies is the default", `open-questions.md:78` says the same, and Package.swift has no package dependencies |
| 14 Where the skill lives | Implementation decision | Copies install.sh's `~/.local/bin/koko` pattern |
| 15 No --wait | Settled fact | Out of Scope already lists it, and the Verify gap bullet states the limit |
| 16 No save | Kept as K2 | |
| 17 Ordering against work in flight | Removed | daily-workflow-gaps 18 (3cd67d9) and 19 (41216c2) have both merged. The only Tickets note left is that MVP 03 Issue 17's spec pass, if it runs after new 02, lists schema 6 |

## 4. Confirmed errors to fix

1. **The lazy revision is not specified (spec Contract Revision and Reply; new 02 and 03).** spec.md:112 defines `changed` as "the revision moved", and :141 bumps "after each loop step". Under the lazy key, both are wrong. Fix the spec and new 02 and 03 to say:
   - The token names a key: equal tokens mean equal keys.
   - A perform first rebuilds the key, bumping the counter if it changed. Then it checks `--if-rev`, handles the events, and rebuilds the key again.
   - `changed` means the key after the events differs from the key just before them. A dry run compares the copy's key with that same pre-events key.
   - Required behaviours in new 03: "send a switch, do no read, then perform with the old token: `revision_conflict`", and "a no-op perform after unobserved hotkey changes: `changed: false`".
   - Reword the glossary's Revision entry to "changes the CLI has observed".
2. **The test-first criterion cites the wrong rule.** It appears in the "Test first (SW-20)" lines of Issues 01-10 and in the spec's Testing Decisions. SW-20 (`docs/swift.md:59`) is about `@Test(arguments:)` and sentence names, and `docs/swift.md` has no test-first rule. Write "Test first: each listed behaviour has a test that fails before the change". Cite SW-19 and SW-20 only for the framework and the test names.
3. **Issue 01:65 says "Issue 03 routes `state` through `perform`".** Drop the sentence. New 02 says how `state` is served.
4. **Issues 03:33, 04:64, 07:32, 08:32 and 09:41 cite a spec section "Open questions" that does not exist.** The section is "Owner decisions". Cite K1, K2 or K3 where they apply, and elsewhere state the default as a fact.
5. **Issue 05:20 says "Both commands record a seat".** That is wrong for send. `sendFrontWindow` follows `seatedZone` and calls `moveMember`, and only `snap` calls `seatApp`. Fix: zone records the seat, while send moves the membership, follows the target's seat and records none.
6. **Issue 05:20 makes a zone number outside 1...9 a usage error.** No zone cap exists: `putFrontWindowInZone` checks only `zones.indices`. Accept any whole number of 1 or more, and let the resolver answer `no_such_zone` with choices.
7. **Issue 09 resolver step 5's refusal names "workspace <selector>", but zone --window takes no workspace selector.** Use "window <key> is not shown; switch to its workspace first". This refusal is now for `zone --window` only.
8. **The SeatsTests case in Issue 09 (:60, :93) is conditional on daily-workflow-gaps 18, which has merged.** Make it unconditional.
9. **Decision 17 (spec.md:291) and the Tickets note (spec.md:319) are stale.** They say 05 and 06 can start now, but both are blocked by 04. They also call 18 and 19 pending, and both have merged. Delete decision 17, and cut the Tickets note to the MVP 03 Issue 17 schema line.
10. **Issues 07, 08 and 09 each add a RandomEngineRun input "if an earlier Issue has not", and they disagree on the entry point.** New 03 adds one input through `perform`. New 04, 05 and 06 add only RandomEvents branches: `RandomEvents.swift`'s header asks for a branch per event case, while `RandomEngineRun.swift`'s header asks only for coverage of the entry points.
11. **The fourth busy case guards nothing (spec.md:137, Issue 08 step 2, decision 4).** ADR-0012:14 keeps the editor draft on the build display's workspace, which is exactly the case the rule allows. The editor already discards a draft, with a HUD, when something changes under it. Remove the case and the note about extending the busy check.
12. **Line numbers "from main at e4cd69e" have drifted in every Issue.** Cite symbols, and keep a line number only where there is no symbol.
13. **The "Manual check after install" boxes in 01 and 03-09 cannot be ticked by the relay agent and repeat 11's items.** Remove them. Their items go into the Release gate (see 5).
14. **Issue 04:95 vs :98 contradict each other, and 04:71 has a wrong "only match" claim.** Both become moot: new 03 creates `perform` and `CommandErrorCode` together, and `Event.switchTo` stays unchanged.

These were listed as errors in the plan. They are design changes, now listed in section 5 as simplifications:

- Ping drops `revision`.
- `ready` is null from the file.
- issues/11 becomes a Release gate.

## 5. Cuts and deferrals

**Cut**

- **Protocol negotiation:** the `protocol_mismatch` code, the client's check of the reply's `protocol`, `app` on every reply, the app-version warning, and `koko --version`. install.sh replaces and relaunches the client and the app together.
  - Ping keeps `app` as `"<shortVersion> (<build>)"`, built from `AppVersion`'s fields, or null when both are nil. `AppVersion.text` gives "Version …", so it is not the same string.
  - The server closes a request with an unknown `protocol` or command without a reply, and the client reports `not_responding`.
- **Error codes `path_too_long` and `shutting_down`.** They are reported as `not_running` and `not_responding`. Exit 69 means only "not running or not responding".
- **`koko state --offline`, the top-level `pid` in state, and `revision` on ping.** Ping is frozen as `{app, ok, pid, protocol, ready, trust}`.
- **`ready` from the file.** It becomes null, like `revision`, `trust` and `focusedDisplay`. From `state.json`, `isLaunched` is true for any saved state, so the value says nothing about a running app.
- **The Engine `read<Value>` envelope.** `state` reads `engine.state` directly on the main actor. `process` mutates state synchronously before its first `await persist` (Engine.swift, `process`).
- **The eager per-step revision bump, the generic `EngineResolution`/`EngineMutation`/`EngineReply<Payload>`, and `refine`.**
- **The reply's `messages`.** The only reachable core announcements are "No zone n" and "No workspace n" (the others come from `observed` and `moveShownWorkspace`), and the resolver refuses both first. `delete`'s destination line and the "Zone ids changed" line go with it. Agents verify with `koko state`.
- **Display ordinals 1..n.** They shift when the lid closes. `focused`, `main` and `<uuid>#<index>` stay.
- **`Event.switchTo(display:)`.** An unnumbered workspace (`id:<n>`) resolves to the existing `.switchTo(id)` when the resolved display is the focused one. With another `--display`, it is refused with "an unnumbered workspace can be switched only on the focused display" (OQ-7). This needs no core change.
- **The fourth busy case (build mode on another display).**
- **`koko templates`.** `no_such_template` lists every name, and the skill lists the built-ins.
- **The CommandPeer type and its pure test.** Inject the allowed uid into the server instead (default `getuid()`). One Live test passes another uid and sees the connection closed without a reply. That tests the real `getpeereid` path.
- **The exit-code mapper in 01.** 01 returns 69 directly, and new 03 adds the single switch.
- **The `DeleteConfirmationModel` init, and the nil/GONE display fallback in `createWorkspace`,** whose display is not optional.
- **The per-command "answered after write" and dry-run Engine tests beyond `perform`'s own, a second socket end-to-end test, and the RandomEngineRun edits in the event Issues.**
- **Glossary additions other than "Revision".** "Read model" is updated, and "Command socket", "Reply" and "Dry run" are not added.

**Deferred**

- **`scripts/smoke/cli.py`.** It can come back as a follow-up that an agent runs on the owner's Mac.
- **`koko save`** (K2).

**Replaced (a choice, not an error)**

- **issues/11 becomes the spec's `## Release gate`.** SW-24 prescribes a Release gate "at the end of an MVP". This is a feature, and bar-bridge 05 used a ready-for-human Issue for the same purpose. The gate is still the leaner option:
  - relay-lite turns ready-for-human into a todo row, so a final Issue makes the relay stop by hand;
  - the gate holds about 10 items, each tagged with its earliest runnable Issue, and is recorded as a ledger line, as mvp-01 did (ledger.md:131).
  - The cost: results have no Issue file. A failure still gets its own follow-up Issue.

**Kept on purpose**

- `send --window` for a parked window. Parked to shown restores on the target's display, and hidden to hidden moves only the membership and stays parked. The plan's deferral would force a `switch` first, which moves focus and parks the display's windows. That breaks user story 8 and the skill's main task. The cost is small, because the frame comes from `.parked(lastShown:)` in the same move helper.
- `send --window` replies with the display the window is shown on afterwards, or null when it is parked:
  - the target is shown on display D: D;
  - otherwise, during show all: the window's own display;
  - otherwise: null.
- New 06 lists as behaviours that both events do nothing during show all and that the resolver refuses "show all is on" and "that display shows no workspace", as `cycleVariant` does. The template name is resolved right after the display, before the show-all and empty-display checks, so the skill's `template <name> --dry-run --json` probe gets the names back.
- `--json`. Removing it was considered and not taken, because it would change Raycast and script output on success. Raycast's silent-mode handling was not checked.
- 01 as its own Issue. Merging 01 into 02 was considered and not taken: the risks do not overlap, and together they would be the largest diff in the feature.
- These stay because other parts depend on them:
  - 0700/0600 plus `getpeereid`;
  - the reply after the write;
  - `--dry-run` and `--if-rev` handled once, in `perform`;
  - the busy refusal;
  - the stale-socket probe;
  - `delete --yes`;
  - `--window` with no focus;
  - the live read model with keys, zone numbers and variants;
  - the skill.

## 6. How to trim the issue files

Target 4-8 KB per Issue, down from 11-21 KB. spec.md is not in `.agent-relay-lite/config.json`'s docs list, so each Issue starts with one line naming the spec headings to read (for example ".scratch/cli-evolution/spec.md: Contract > Reply, Error codes"). After that line, an Issue holds only what is new to it:

1. **What to build**, in 3-8 lines: the user-visible behaviour plus its changes to the Contract.
2. **Code pointers** by symbol, only for code the agent must edit or copy.
3. **Gotchas**, one line each. Keep:
   - close() does not wake a blocked accept on Darwin;
   - the 103-byte `sun_path` limit;
   - never look up app names for the revision key;
   - the lazy revision rules (4, item 1);
   - `ReadModel` is Encodable-only, so the state reply carries the exact `encoded()` text and is never re-serialised (kk.py parses it);
   - `AccessibilityTrust` gets no raw value, and the wire spelling comes from an exhaustive switch;
   - `focusedDisplay` is set only for the live source, never from `targetDisplay` on a decoded file;
   - `queuedEventCount` counts envelopes;
   - `perform` is never given `observed`, `parkLanded`, `launched` or `quit` (a doc comment), and the dry-run copy skips the landed-park fold;
   - copy `holdsWrites`/`release()` from `FakeBarSnapshotFile` into `FakeRuntimeStateFile`;
   - a hidden-to-hidden `sendWindow` emits no park;
   - `mintWorkspace` is deterministic from `nextIDs`;
   - codesign seals `Contents/Resources`;
   - use `ln -sfn`.
4. **Acceptance criteria** as behaviours to cover, plus the exact-JSON contracts. The agent names the tests (SW-20). Do not prescribe 15-20 test names.
5. **Blocked by** and **Status**.

Delete from every Issue:

- restated Contract text;
- "What exists today" tours that repeat the Premises table;
- Files lists naming files that earlier Issues have not created yet;
- exact type signatures, thread designs and lists of ADR bullets;
- section-by-section doc-edit scripts and line-level bash edits;
- "Owner question" notes, except K1 in 05 and 06 and K3 in 04;
- repeated warnings (the settings.json backup, never quitting Herdr or T3, RandomEvents conflicts), which are stated once in the Tickets section or the Release gate;
- every manual-check box.

Changes to spec.md:

- Owner decisions shrinks to K1-K3, with a one-sentence preamble.
- Tickets has 7 rows: 01 → 02 → 03 → {04, 05, 06}, run one at a time, → 07.
- Add `## Release gate`.
- Rewrite the Engine request path:
  - lazy revision and direct main-actor reads;
  - `perform` with no generics, no `refine` and no messages;
  - a yield that is not enqueued closes the connection.
- Trim the Contract to match the cuts.
- Shrink the 9-order Premises row to one line pointing at K2.
- The dated "reopened by the owner" lines in `mvp-02-scope.md` and `future-candidates.md` go in the commit that accepts the spec.

## 7. Skeptic objections

| Objection | Verdict | Reason |
|---|---|---|
| send --window must handle parked windows | Accepted | `sendFrontWindow`'s `.shown` guard exists because the front window is shown by definition. The rest of the body works with `.parked(lastShown:)` as the frame. During show all every window is shown (invariant 5), so only the parked case was really cut |
| The lazy revision leaves if-rev and `changed` unspecified | Accepted | See 4, item 1. A pre-check rebuild and key-based `changed` are required, and two behaviours pin them |
| Decision 9 is still an owner call | Accepted (K3) | The seat persists and steers future windows. One part of the objection misreads OQ-12's 2026-11-23 revision: the parenthetical lists moves that now *do* update a free window's placement. The conclusion holds on the other grounds |
| New 03 is too big and has no fallback split | Accepted in part | The merge is kept. A split line is named in section 1 |
| New 06 loses the show-all and empty-display guards, and the probe order | Accepted | `cycleVariant` refuses in show all. The template name is resolved before those checks |
| Gotchas from the old 02 and 03 are lost | Accepted | Added to the gotcha list in 6 |
| Issue 11 vs SW-24 is a choice, not an error | Accepted | SW-24 says "at the end of an MVP", and bar-bridge 05 is a ready-for-human end check. Moved to section 5 as a replacement, still recommended |
| Ping without revision in the spec, and `ready` from the file, are not errors | Accepted | Moved to simplifications. Both changes are still taken |
| Use the existing `.switchTo(id)` for unnumbered workspaces | Accepted | Its handler uses `targetDisplay`. It is free when the resolved display is the focused one, and refused otherwise |
| The reason given for busy is wrong | Accepted | `switchDesk` clears `namePrompt`, and the Busy line is reworded |
| The archived spec is used inconsistently; the `app` format and unknown protocol are loose | Accepted | The archived spec is cited for the socket only. The `app` format and the close-without-reply behaviour are stated |
| An inlined peer check cannot be tested | Accepted, with a different fix | A pure `peer == server` helper test proves nothing. The allowed uid is injected, and a Live test runs the real check |

No objection was rejected outright. Where a remedy was changed, the table says how.

Not verified: nothing was built and no tests were run. The Darwin accept-wake gotcha, Raycast's silent-mode output, and whether the sandbox setting `allowUnixSockets` expands `~` were not checked.
