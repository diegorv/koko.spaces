# CLI, command dispatch, revision and read model audit

Reviewed commit 8a893529923ce3ef7d343f73a1893a4cae272249, ADR-0013, the CLI/read-model specs, command selectors, mutation dispatch, revision keys, CLI output/fallback and existing issue history. All reproduction sequences below use the pure reducer or a fake Engine. Do not try the deletes against a live desk.

## Destructive CLI commit can remove another profile's saved arrangement

High impact, conditional on two profiles sharing a combination and the active profile changing between preview and commit. One saved arrangement is permanently removed. Related Settings ticket `.scratch/bug-audit-2026-11-30/issues/01-arrangement-removal-profile.md` explicitly leaves ordinary CLI behavior alone. The UI's alert is not involved. Reusing its eventual atomic expected-profile mechanism is feasible. The keyed CLI preview/commit path would still require coverage.

1. Create two profiles A and B with the same slot mapping, the same preferred displays (empty suffices), and one saved arrangement each for the connected combination. Select A.
2. Read revision R and run `koko arrangement remove <combination> --dry-run --if-rev R --json`. The reply names profile A.
3. Switch to profile B without moving a window. The read model used for revision is the offline projection, which omits arrangement/profile/slot; R is still valid.
4. Run the identical operation without `--dry-run`. The saved arrangement in B is removed, while the one the preview named in A remains. A new preview would have named B.

Source trace: `ReadModel.swift:382–389,449–456` omits the profile from the revision key. `Engine+Revision.swift:29–34` accepts equal keys. `CommandResolver.swift:948,984–989,1024–1032` resolves and reports using the profile at execution. `WorkspaceState+SavedArrangements.swift`, `removeArrangement(for:)`, deletes from the current profile. User-visible evidence of the mistaken target is the two different profile names in the preview and commit replies with the same token.

The existing spec deliberately excludes live-only profile information from the desk revision and defines ordinary removal against the active profile. Therefore the proposed correction should bind the intended profile for guarded/destructive use, or explicitly expand the revision contract, while retaining ordinary unguarded use. Verify a stale confirmation leaves both records, a fresh one removes only the chosen record, and a same-profile change-back remains acceptable. A broader alternative is an explicit profile selector for guarded destructive arrangement commands.

## Workspace names colliding with IDs cause deletion of the wrong workspace

P2 likelihood because the user must create a workspace whose literal name is a canonical reserved ID. Severe effect in that case: the wrong workspace's variants, placements and waiting places are discarded. The CLI already protects against the equivalent numeric-name collision (`.scratch/archived/explicit-cli/issues/05-digit-only-names-are-refused.md`); this spelling was not covered.

Start with one display and workspace 1. Create workspace 2 named Old project. Run `koko new --name id:2 --display main`, creating workspace 3. Its printed name is id:2. A script that passes that unique name to `koko delete id:2 --yes --display main --into 1` deletes Old project (id 2) and leaves the named workspace standing. An explicit stable ID obtained from the returned object's id field is safe. This is a name validation/representability defect, not a race or a proposal to change ID selector precedence.

Source trace: `CommandParser.swift:276–283,375–383,880–884` accepts both new and rename with this name. `CommandResolver.swift:1137–1143` checks the reserved ID spelling before matching names. `CommandResolver.swift:456–460,481–484` selects that workspace for the deletion event. `WorkspaceState+Delete.swift:72–78` moves members, drops waiting places and deletes the original workspace. Reject canonical ID-shaped names where the CLI creates/renames workspaces, give a clear usage message, retain the meaning of stable ID selectors for legacy state and test the unrelated ID remains reachable by its intentional selector.

## Verification source

`AuditCLITargetTests.swift` beside this report contains the two minimized KokoCoreTests regressions. The root agent coordinates Swift execution. The profile test exercises the exact revision-key equivalence and real removal reducer. It does not start a socket or simulate UI scheduling. The name case feeds real parser input, resolves create and delete through the production command resolver, and checks the unrelated workspace survives. No issue was found requiring a new ticket for wire reply encoding, basic flag decoding, standard CLI output or offline fallback within this pass.
