---
name: koko
description: Drive koko spaces, the window manager on this Mac, with the `koko` command. Use when arranging windows, workspaces, zones or displays of koko spaces.
---

# koko

`koko` asks the running koko spaces app over its command socket and prints the app's reply. Every desk change goes through `koko`; full usage is in `koko --help`, which works with koko closed.

Words: a **workspace** is a named group of windows with an optional number; each **display** shows one workspace. A workspace's **zones** are the rectangles of its layout; a **template** is a layout to copy in; a **variant** is one named arrangement of a workspace, with its own zones and **seats** (the apps each zone takes). `koko state` prints the **read model**, whose **revision** guards the parts of the desk listed in step 6. A **dry run** checks a command and changes nothing.

## The loop

1. `koko ping`. Stop and tell the owner when it exits 69 (`not_running`), when `trust` is not `"trusted"`, or when `ready` is `false`.
2. `koko state`. Act only when `source` is `"live"`. With `"file"` you have the last saved desk. Tell the owner a live reply is unavailable and stop.
3. Plan with stable selectors:
   - window: `windows[].key`. Skip windows with `leftAlone: true`; `send`, `zone` and `focus` refuse them.
   - workspace: prefer its number (`1`-`9`) or `id:<n>` from `workspaces[].id`. A name also works, matched without case, but it can be ambiguous, and a default name changes on `renumber`. A workspace named with one digit from 1 to 9 is reached only by `id:<n>`, since that digit reads as a number. The CLI cannot make an all-digit name; one set in the Settings window, the build panel, `settings.json` or a raw socket request can exist.
   - zone: select it by `zones[].number`. A zoned window records the zone's id in `windows[].zone` and its number in `windows[].zoneNumber`.
   - variant: `variants[].number`, chosen by its `zones` and their seated `apps`, not by name alone.
   - template: chosen by its `zones` in `koko templates`, not by name alone.
   - display: pass its key from `displays[].id`. In live state, `slot: "built-in"` identifies the laptop panel even when macOS uses a translated name. Use `slot` or `name` to match the owner's description of an external monitor. Ask which one they mean if the description matches more than one. `isMain` identifies the display with the main menu bar. `focusedDisplay` (live only, not in the revision) is the key of the display a hotkey and `--display focused` act on; when the owner means the current display, pass that key rather than `focused`.
   - Use `activeWorkspaceNumber` and `zoneNumber`. `displays[].activeWorkspace` is the workspace's id, not its number; `displays[].activeWorkspaceNumber` is its number, `null` when it is unnumbered or the display shows none. After `renumber` the id and the number differ.
   - visibility: `shown` and `parked` describe where koko expects the window. A parked window's `display` is the last display it was on, or the main display if that display disconnected. A left-alone window in a hidden workspace can read `shown`, and a failed restore can leave a window off screen even with `shown` and `leftAlone: false`. Use the steps under “When the screen differs” if the owner sees a different result.
   - preferred display: a workspace's preferred display is `workspaces[].preferredDisplay`, a slot of the active profile (`"externo 01"`, `"built-in"`), or `null`; the display with that slot in `displays[].slot` is the preferred one. `--if-rev` guards it.
   - `showingAll: true` means every command that would move windows (`switch`, `move-workspace`, `swap`, `new`, `delete`, `send`, `zone`, and `template`, `variant` or a `variant-delete` of the active variant on a shown workspace) is refused with "show all is on; run koko show-all --off first". Run `koko show-all --off` first, not a `switch`.
4. Check the plan: run each command with `--dry-run --json`. The reply's `changed` and `display` say what it would do, and `acted` names the workspace (`id`, `name`, `number`), window (`key`, `app`) and variant (`number`, `name`) it would act on, each only when the command has one. Check that `acted` names the target you meant; if not, change the command before acting.
5. Act: run it with `--if-rev <revision> --json`, the revision just read. Check `acted` in the reply again. Pass the revision from each reply to the next command, even when it stays the same.
6. On `revision_conflict` (exit 5), read `conflict.changed` in the reply. When it names nothing your plan uses, retry with the reply's new `revision`. Otherwise, or when it is `null` (koko cannot tell what changed), go back to step 2: read `koko state` and plan again. Never resend a command with the revision that was refused.
   koko compares a retained revision with the current revision key, so a change undone since can pass the check. Window and waiting-place titles, app names and native window bindings (including PID and window ID) are outside that key, and so are display names, `displays[].slot`, `arrangement`, `focusedDisplay` and `trust`: a profile or slot-rule change, `arrangement save` or `arrangement remove` moves the revision only when it changes a `preferredDisplay`; `arrangement apply` moves it when it changes what a display shows or where a window is. Tokens from another run or outside the last 32 revisions produce a conflict with `changed: null`.
   `conflict.changed` lists these scopes:
   - `"displays"`: a display connected or disconnected, or a display's frame, visible frame, main-display status, shown workspace or that workspace's number changed; `"showingAll"` and `"ready"` name their respective state fields; `"workspaces"`: a workspace was created, deleted or reordered.
   - `"workspace:id:<id>"`: that workspace's number, name or preferred display; with `.windows`, `.zones`, `.variants` or `.waiting`, that list. `<id>` is `workspaces[].id`, not the number.
7. Verify: read `koko state` again and check each window's workspace, `placement`, `zoneNumber` and `visibility`.

## Commands

Each command that changes the desk also takes `--dry-run`, `--if-rev <revision>` and `--json`.

- `koko switch <workspace>`: show a workspace where it lives. A workspace a display shows stays there, and when another display shows it, the keyboard goes there. A hidden one is shown on its own display: its preferred display, else the display its last focused window is parked on, else the main display. For a shown workspace the switch is the focused display's, as a hotkey's is, also when that display already shows it (the reply's `display` still names the display showing it); for a hidden one it is its own display's. It ends build mode when the owner is building on that display (read the reply's `ended`). It never moves the mouse pointer.
- `koko switch <workspace> --display <display>`: show a workspace on a display. A workspace another display shows is refused.
- `koko move-workspace <workspace> --display <display>`: put a workspace on a display; the workspace that display showed is hidden. When another display showed it, that display then shows a hidden workspace that prefers it, else an empty one, else a new one.
- `koko swap <workspace> --display <display>`: exchange two displays' workspaces: the workspace, shown on another display, goes to the display, and the one that display showed goes where it was. A hidden workspace is refused.
- `koko send <workspace> --window <key>`: move a window to a workspace.
- `koko zone <n> --window <key> [--seat]`: put a window in zone n of its workspace, which a display must show; `--seat` also seats its app in that zone of the active variant.
- `koko focus <key>`: raise a shown window and give it the keyboard, on its own display.
- `koko focus-display <display>`: give the keyboard to a display's front window. No window moves and nothing ends, show all and build mode included.
- `koko template <name> --workspace <workspace>`, `koko variant <name|n> [--gather] --workspace <workspace>`: apply a template, or make a variant active, on a workspace, shown or hidden. Neither gathers; `--gather` also takes, for each app the variant seats with no window there, one parked window from a hidden workspace, and is refused for a hidden workspace.
- `koko variant-add <name> --workspace <workspace>`, `koko variant-rename <name|n> <new-name> --workspace <workspace>`, `koko variant-delete <name|n> --yes --workspace <workspace>`: add, rename or delete a variant of a workspace.
- `koko seat <bundle-id> <n> [--variant <name|n>] --workspace <workspace>`, `koko unseat <bundle-id> [--variant <name|n>] --workspace <workspace>`: seat an app in zone n of a variant (the active one by default, which `acted.variant` names) of a workspace, or remove its seat there. No window moves. Seats, like zones, are kept per set of connected displays: a set koko has seen before keeps its own seats, and a new one starts with a copy of the last set's.
- `koko new [--name <name>] --display <display>`: create a workspace and show it; the reply's `workspace` has its `id` and `number`.
- `koko rename <workspace> <name>`; `koko delete <workspace> --yes --display <display> --into <workspace>`: `--into` (required, also with `--dry-run`, never the deleted workspace) names the workspace its windows join, shown or hidden; the reply's first message says "N windows moved to <name>" ("1 window moved to <name>" for one). A display that shows the deleted workspace switches to its previous workspace, else the lowest-numbered hidden one; `--display` only decides whether that switch takes the keyboard (it does when `--display` is that display).
- `koko renumber <workspace> <n>`: give a workspace number n (1-9); the workspace that held n takes the old number. Rules, preferred displays and variants follow the workspace; no window moves. A default name follows its number: "Workspace 5" renumbered to 2 becomes "Workspace 2", and the other workspace, when its name is "Workspace 2", becomes "Workspace 5". A name the owner gave stays. Renumbering a workspace with no number (selected as `id:<id>`) takes n from the workspace that held it. That workspace is left with no number (the reply says "<name> now has no number", and a default name becomes "Workspace 10" or up), and its rules and preferred displays for n are removed with no message listing them. Read `koko rules` before and after. Read `koko state` again before using a number or a name selector.
- `koko save <name> [--overwrite] --workspace <workspace>`: store a workspace's zones as a template.
- `koko show-all`: bring every window on screen; `koko show-all --off` ends it. Each replies `changed: false` when the view is already that way.
- If `koko new` is refused on another display while the new workspace's name prompt is open, ask the owner to confirm the name with Return, then retry. Build mode can stay on. If `koko show-all` is refused while building, ask the owner to use their configured build-mode shortcut (default ⌃⌥⌘M) to end build mode and keep the workspace. Esc in the new workspace's name prompt can cancel creation and delete that workspace.
- `koko templates`: the templates and their zones.
- `koko rules`: the app rules (`appRules`, each an app's bundle id, a workspace number and `"switch": true` for a switch rule), the active profile's preferred displays (`preferredDisplays`, each a workspace number and a slot) and each connected display's slot (`displays`, each a display key, its `slot` or `"unclassified"`, and its `uuid`).
- `koko rule-set <bundle-id> <workspace> [--switch]`, `koko rule-remove <bundle-id>`: set or remove the rule for new windows. While koko is running, it checks the rule when a new window joins in normal view with the new workspace's name prompt closed, the displays settled, and the window unclaimed by a waiting place. Holding the left mouse button delays the join until a scan after release. For a window opened outside its target workspace and eligible to move, a quiet rule places it on the display showing that workspace or parks it if hidden, without switching or focusing. The HUD says "<app> opened in <workspace>", adding "(hidden)" when parked. Among the windows routed by `--switch` rules in one scan, koko uses the last one eligible to move. It shows that window's workspace and requests focus for that window. Other ruled windows can stay parked if their workspaces remain hidden. `rule-set` without `--switch` clears it.
- `koko profile list`, `koko profile add|remove|use <name>`: the display profiles (places the owner works in, each with its own slot rules) and the active one, whose rules give each display its slot (`displays[].slot` in `koko state`: `"externo 01"`, `"externo 01#0"` for two matching one rule, `"built-in"` for the Mac's panel, or `"unclassified"`). A new profile is not active until `use`. koko also chooses the active profile at launch and when the displays change: the one profile whose rules match a connected display (not the built-in panel) wins, and with none or several the last one stays; `use` holds until the next display change. `remove` also deletes that profile's slot rules, preferred displays and saved arrangements. Removing the active one leaves none active until `use` or a display change picks one, and until then `prefer` and `arrangement save|apply|remove|show` are refused. Run `remove` only when the owner asks.
- `koko display-rule list <profile>`, `koko display-rule add <profile> <slot> --name <text>|--uuid <uuid>`, `koko display-rule remove <profile> <slot>`, `koko display-rule add-uuid <profile> <slot> <uuid>`, `koko display-rule rename <profile> <slot> <new slot>`: a profile's slot rules. A rename carries that profile's preferred displays and saved arrangements to the new name; another rule's slot is refused. A UUID match wins over a name match; copy a UUID from `displays[].uuid`. An unknown profile or slot is `usage` (exit 2) with the names that exist as `choices`. No window moves. Renaming a slot that a workspace prefers in the active profile changes its `preferredDisplay` and can advance the revision.
- `koko arrangement save`, `koko arrangement apply [<combination>]`, `koko arrangement remove [<combination>]`, `koko arrangement list`, `koko arrangement show [<combination>]`: the saved arrangement of the active profile for the connected monitor combination (`arrangement` in `koko state`: `combination` such as `"built-in,externo 01"`, `profile`, and `saved`). `save` records each slot's workspace and the workspaces' zones and placements. It also sets the rule of each app with at least one tracked window whose windows and waiting or provisional places all belong to the same numbered workspace: an existing rule keeps its `--switch`, and a new one gets none. The reply's second message counts them ("App rules: N from the desk"). It keeps the other rules. On quit, koko updates an existing arrangement for the active profile and connected combination if it tracks at least one window. Only an explicit save creates the first arrangement or updates the rules. When that combination returns in the same profile, koko applies the saved arrangement. `apply` does this immediately, and only for the connected combination: another saved one is `refused` (exit 4). `list` prints every profile's arrangements, each with `profile` and `savedAt` (UTC, `null` for an old save). `apply`, `remove` and `show` look only in the active profile. `show` lists its slots, workspaces, zones and placements. Run `save` only when the owner asks. Saving an empty desk or asking for a missing arrangement is a usage error (exit 2). With no active profile, the mutation is refused.
- `koko prefer <workspace> '<slot>'`, `koko prefer <workspace> --clear`: set or clear the slot a workspace prefers in the active profile (another profile keeps its own). A monitor that arrives with that slot shows the workspace when the profile has no saved arrangement for the new combination; a hidden workspace opens there when a `--switch` rule brings it into view, or when the owner clicks its bar pill or presses ⌃⌥⌘ and its number; and a move away from that display fills it with the workspace. `koko switch` without `--display` reads it too, for a hidden workspace. A rule without `--switch` never reads it, and neither does `koko switch --display`, which names its display. A slot the profile does not have is `usage` (exit 2) with the known slots as `choices`; no active profile is `refused`. `prefer` moves the revision, so `--if-rev` guards it.

## Rules

- After `template` or `variant`, read `koko state` again before the next `zone`. Applying a template creates new zone ids. Activating a variant can reuse its saved layout and zone ids. Select zones by their numbers in the active layout.
- To make a new arrangement, run `koko variant-add <name> --workspace <workspace>`: a copy of the active variant becomes the active one and nothing moves. Then shape it with `koko template` or `koko zone --window`.
- A workspace or variant name of digits only (`3`, `12`) is a usage error (exit 2) on `rename`, `new --name`, `variant-add` and `variant-rename`, also with `--dry-run`. A name with anything else in it, such as `3a` or `Room 3`, is fine.
- After deleting a variant, read `koko state` again: the numbers of the variants after it shift down by one. Deleting the active variant activates the first remaining variant and its layout.
- `--display` is required on `move-workspace`, `swap`, `delete` and `new`. Without it the command is a usage error (exit 2), also with `--dry-run`. `switch` takes it or not: without it, koko uses the display that shows the workspace or, if hidden, its own display. Pass the display key from `koko state`; `--display focused` names the display a hotkey acts on, which a click or an activation can change between your read and your command, and `--if-rev` does not guard it. Quote a display key, `--display '37D8832A-2D66-02CA-B9F7-8F30A301B230#0'`: a `#` at the start of a shell word starts a comment.
- Name the workspace: `template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat` and `unseat` require `--workspace <workspace>` (a number, a name or `id:<n>`, as for `switch`) and take no `--display`; a missing `--workspace`, or a `--display`, is a usage error (exit 2), also with `--dry-run`. The workspace may be hidden: its arrangement changes and no window moves until it is shown. The reply's `display` is the display that shows it, `null` when it is hidden.
- Name the window: `koko send <workspace> --window <key>` and `koko zone <n> --window <key>`. `--window` is required; there is no implicit window, and a missing one is a usage error (exit 2), also with `--dry-run`. `--window front` is the window koko last saw focused on the focused display, as a hotkey uses: it can be your own terminal, is never "the window you mean" and moves the keyboard as the hotkey does, so name a key. With a key the keyboard focus stays where it is.
- Run `koko focus <key>` last, once `koko state` shows the arrangement you meant, because it takes the keyboard from your terminal. Its reply is `changed: false` and `focusOnly: true`; that is success. `koko state` cannot show whether the window came forward (verify gap).
- To put a workspace on a display, run `koko move-workspace <workspace> --display '<key>'`. The workspace that display showed is hidden, never moved to the other display. When another display showed the workspace, the reply's `messages` say what that display now shows ("<display> now shows <workspace>", " (new)" when koko created it, and then the reply's `workspace` names it); the dry run says it too. When it is hidden, the display switches to it. The keyboard goes to that display. To focus it where it already shows, use `koko switch <workspace>` without a display.
- Before a `move-workspace` of a workspace another display shows, dry-run it and tell the owner what that other display will then show (the `messages` line, with " (new)" when koko would create a workspace for it). When the owner wants the two exchanged, use `swap`.
- What a move puts on the display it left depends on the preferred displays. `workspaces[].preferredDisplay` is in the revision, so `--if-rev` guards it; app rules are not, and `koko rules` lists both. Read the reply's `messages` for what the display now shows.
- A display shows one workspace at a time. If the owner wants workspaces 2 and 3 on the Dell, read its slot from `displays[].slot` in live state. If it is `"unclassified"`, add a slot rule with `koko display-rule add` first. For a Dell with the slot `externo 01`, run `koko prefer 2 'externo 01'` and `koko prefer 3 'externo 01'`. Either hidden workspace can then open on the Dell from its bar pill, number hotkey, a switch rule or `koko switch <workspace>`. An explicit `switch --display` uses the named display.
- No command sets a zone's accordion mark. A zone is an accordion only through a template or a variant that carries one, a non-null `accordion` in `koko templates` or in `variants[].zones[]`: apply it with `koko template` or `koko variant`. The built-in templates carry none. Otherwise ask the owner to mark the zone in build mode.
- To exchange two displays' workspaces, run `koko swap <workspace> --display '<key>'`; it never creates or hides a workspace.
- A `switch --display` to a workspace another display shows is `refused` (exit 4) and changes nothing, with `--dry-run` too; its `message` names the display that shows it and that display's key. To bring the workspace to the display you named, run `koko move-workspace` or `koko swap`; to go to the display that shows it, run `koko focus-display '<that key>'`.
- Run `koko focus-display '<key>'` last too: like `focus`, it takes the keyboard from your terminal. Its reply is `changed: false` and `focusOnly: true`, with `display` the display named; that is success. Only `focus` and `focus-display` reply `focusOnly: true`.
- Read `ended` in every reply of a command that changes the desk: the modes and prompts the command ended, in this order, from `"showAll"`, `"buildMode"`, `"namePrompt"`, `"templatePrompt"` and `"variantPrompt"`, `[]` when none; with `--dry-run`, the ones it would end. A non-empty `ended` makes `changed: true` even when the revision stays, since build mode and its prompts are not in `koko state`. `"buildMode"` or a prompt in it means the owner's build mode or open prompt is gone: tell the owner.
- No command opens an app. Arrange only windows that are already open (`koko state` lists them), and tell the owner which app to open when one is missing.
- Pass `--yes` when applying `delete` or `variant-delete`. Both accept `--dry-run` without confirmation.
- Nothing keeps your own terminal on screen: a command may park it, for example a switch on its display or a `send` of its window. The owner gets it back with a koko hotkey.
- A successful mutation reply reports the outcome in the running app. A disk write can fail and be logged while the command succeeds, and macOS may still be moving the windows. Read live `koko state` to verify the recorded placement. If the owner sees a different result, follow “When the screen differs.”
- Read `koko rules` before you write a rule, and again after, to verify it.
- A rule and a preferred display are kept by workspace number, so a workspace with no number cannot have one (`refused`). They follow the workspace: `renumber` moves them, except that renumbering a workspace with no number drops those of the number it takes, and `delete` removes them (its reply's `messages` list each rule and preferred display removed), so a workspace created later with that number has none.
- A rule affects only the app's new windows; it moves no open window. To move the open ones, run `koko send <workspace> --window <key>` for each window in `koko state` whose `bundleId` matches.
- The bundle id of an open app is `windows[].bundleId` in `koko state`; of a closed app, the output of `osascript -e 'id of app "Name"'`. It is matched exactly, case included, and koko does not check it: a typo gives a rule or a seat that no window ever takes.
- In normal view with the new workspace's name prompt closed, a returning window can fill a waiting place even while the displays are settling. It gets its remembered workspace and placement ahead of any rule or seat. See `workspaces[].waiting` in live state. App rules and seats on another display require that same view and a settled observation (unchanged displays and no pending desk re-assert). A rule picks the workspace and a seat there picks the zone. A seat on another display can route only an app without a rule. A window that joins where it opened can take a local seat even while building or while the displays are settling.
- When a quiet rule routes a window to a hidden workspace, koko parks it there unless the window is left alone. A tab torn out of a ruled browser can disappear this way. `koko switch <workspace>` shows it.
- To give an app that is not open a zone, seat it: `koko seat <bundle-id> <n> --variant <m> --workspace <workspace> --if-rev <revision> --json`. The seat applies to windows routed to that workspace while the variant is active. A hidden seat alone cannot bring a new window into the workspace. No variant change gathers: to pull a parked window of it out of a hidden workspace into a shown one, apply the variant with `--gather` (`koko variant <m> --gather --workspace <workspace> --if-rev <revision> --json`); the reply's `messages` list each window gathered. Seating opens nothing: tell the owner to open the app when its window is needed now.
- `seat` moves no open window. For an open window on a shown workspace, use `koko zone <n> --window <key> --seat`, which places it and records the seat in the active variant (`acted.variant` names it).
- `koko send <workspace> --window <key>` into a workspace that seats the window's app puts the window in that seat's zone, not at its old frame. The reply's `messages` then include "<bundle-id> went to zone <n> (seat) of <workspace name>", after the "moved to <display>" line when the window changes display. No such line means no seat placed it.
- On the build display during build mode, snapping with `koko zone`, a zone hotkey or a drop records the app's seat. A free drop that stays on the build display can move or remove an existing seat. Elsewhere those actions preserve seats unless you pass `--seat` to `koko zone`. Sending a window or dropping it freely across displays preserves the seats on both sides. Remove one explicitly with `koko unseat`.
- Verify a seat with `koko state`: the app is in that variant's `variants[].zones[].apps`.
- Pass `prefer` a slot, quoted when it has a space, never a display key or an ordinal.
- `rule-set` and `rule-remove` answer `changed: true` without moving the revision: app rules are not in `koko state`. `arrangement save` can answer `changed: true` from the rules alone, the same way. `prefer` does move it.
- `koko ping`, `koko state`, `koko templates`, `koko rules`, `koko profile list`, `koko display-rule list`, `koko arrangement list` and `koko arrangement show` always print JSON and take no `--json` (passing it is a usage error, exit 2). Their errors go only to stderr, without `choices`. Commands that change the desk print nothing on success unless given `--json`, so always pass `--json` to read the reply.

## Arranging several apps

To put several apps in the zones of one workspace, shown or hidden:

1. `koko template <name> --workspace <workspace>`, then `koko state` for the new zone numbers.
2. `koko seat <bundle-id> <n> --workspace <workspace>` for each app.
3. `koko send <workspace> --window <key>` for each window not yet in the workspace. A window whose app the workspace seats lands in its seat's zone, also in a hidden workspace, where it takes that zone once the workspace is shown. A window already there keeps its place (the `seat` reply says it stays where it is).
4. Show the workspace on the display the owner wants: `koko switch <workspace> --display '<key>'` when it is hidden, `koko move-workspace` when another display shows it, then `koko zone <n> --window <key>` for each window that was already in the workspace.

Pass each command the previous reply's `revision`. On a `revision_conflict` mid-plan, read `conflict.changed` (step 6): when it names none of the workspaces, windows and zones the rest of the plan uses, go on with the new revision; otherwise, or when it is `null`, read `koko state` and plan again.

## When the screen differs

When the owner sees something other than what koko replied:

1. Read `koko state` again and compare its `revision` with the last reply's: a different one means the desk changed since.
2. Match each display's `activeWorkspace` to `workspaces[].id` to find its workspace name, even when the workspace is unnumbered. A null `activeWorkspace` means the display shows none.
3. Check `showingAll`.
4. Read koko's log and look for `effect not carried out`:

   ```sh
   /usr/bin/log show --last 10m --info --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'
   ```

   Use the full path: zsh has a `log` builtin. The `process` term leaves out the lines koko's own tests log under the same subsystem. For the event lines alone, add `AND category == "events"` inside the predicate.

   macOS keeps those lines only for hours. koko also keeps its own copy of the event and request lines, and of its error and lifecycle lines, in `~/Library/Application Support/dev.diegorv.koko-spaces/`, one `events-AAAA-MM-DD.jsonl` file per UTC day (kept 30 days, and the oldest go first past 100 MB). Read it with `koko log --last 50`, `koko log --category socket --last 20` for the CLI requests, or `--json` for one JSON record per line. Its times are UTC (`…Z`); `log show` prints local time. `koko log` needs no `sudo` and works while koko is not running. The `effect not carried out` lines are in it, so `koko log --category effects` finds them after the unified log has dropped them. Each run starts with a `launch` line in category `app` naming the build. `--private` adds each line's private part (names, paths, error text) after ` | `.
5. Tell the owner how the recorded placement differs from what they see. Leave the desk as it is unless they request another placement attempt. Repeating `zone` for the same window and zone, or reapplying the active variant on a shown workspace, can request the same placement again. The reply cannot confirm where the window landed.

## Errors

With `--json`, a desk command writes a single reply on stdout. A successful `koko log --json` writes one JSON object per matching record. Errors carry `ok: false` and an `error` object with `code`, `message` and `choices`. For a selector error, `choices` lists the valid selectors (workspace selectors, display keys, zone numbers, template names, variant numbers then names, window keys, or the `id:<n>` of each workspace a shared name matches). Pick one of them; when none fits the owner's intent, ask the owner.

| Exit | Meaning | Codes |
| --- | --- | --- |
| 0 | done, no-op included (`changed: false`) | |
| 1 | `koko state` found no readable `state.json` with koko closed, or `koko log` found no event log or could read none of its day files (`koko log --json` also prints the error object on stdout) | `no_event_log`, `cannot_read_event_log` (`koko log`) |
| 2 | usage: fix the command line, or name a profile, slot or saved combination that exists | `usage` |
| 3 | a selector matches nothing, or a name matches several | `no_such_workspace`, `no_such_display`, `no_such_zone`, `no_such_template`, `no_such_variant`, `no_such_window`, `ambiguous` |
| 4 | koko will not do it; `message` says why | `not_trusted`, `not_ready`, `refused`, `shutting_down` |
| 5 | the desk differs from the one your revision saw: read `conflict.changed` (step 6) | `revision_conflict` |
| 69 | koko is not running, not responding, or another build | `not_running`, `not_responding`, `protocol_mismatch`, `path_too_long` |

## Settings

The owner adds these; show them as an example and leave the settings files to the owner.

```json
{
  "permissions": {
    "allow": ["Bash(koko *)"]
  },
  "sandbox": {
    "network": {
      "allowUnixSockets": [
        "/Users/<you>/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock"
      ]
    }
  }
}
```

- `Bash(koko *)` lets `koko` run without a prompt; `Bash(koko:*)` is the same rule. See https://code.claude.com/docs/en/permissions.
- `sandbox.network.allowUnixSockets` matters only when the session is sandboxed: it lets sandboxed commands reach koko's socket. Use the absolute path with the owner's home folder. See https://code.claude.com/docs/en/settings-reference#sandbox-network-allowunixsockets. A sandbox that blocks the socket can make `koko ping` look like koko is not running.

## Worked example

Two displays; the owner wants workspace 2 on the second display in Halves, Safari left and Terminal right.

1. Read the desk.

   ```sh
   koko ping
   koko state
   ```

   Note `revision` (say `"68444:13"`), the two keys in `displays[].id` (the second display's key is `'<second display key>'` below), workspace 2's `id`, and the `key` of the Safari window (`41`) and the Terminal window (`57`).

2. Show workspace 2 on the second display.

   ```sh
   koko switch 2 --display '<second display key>' --dry-run --json
   koko switch 2 --display '<second display key>' --if-rev 68444:13 --json
   ```

   The reply's `acted` is `{"workspace":{"id":<workspace 2's id>,"name":…,"number":2}}`: the workspace you meant.
   A `refused` reply (exit 4) whose `message` says workspace 2 is shown on the main display means nothing changed. Then put it on the second display with `koko move-workspace 2 --display '<second display key>' --if-rev 68444:13 --json`: the second display's workspace is hidden, and the reply's `messages` say what the main display now shows. Use the new revision from here on.

3. Apply the template, then read the state again, because the zone ids changed.

   ```sh
   koko template Halves --workspace 2 --if-rev 68444:14 --json
   koko state
   ```

   The reply's `display` is the second display's key, the display that shows workspace 2.

4. Send the two windows that are not yet in workspace 2.

   ```sh
   koko send 2 --window 41 --if-rev 68444:15 --json
   koko send 2 --window 57 --if-rev 68444:16 --json
   ```

   Each reply's `acted` names the window and workspace 2, for example `{"window":{"app":"com.apple.Safari","key":41},"workspace":{"id":<workspace 2's id>,"name":…,"number":2}}`. A window that was on the main display also gets a line in `messages`, "com.apple.Safari moved to <second display name>", which the HUD shows too: workspace 2 is shown there, so the window moves to that display.

5. Put them in zones 1 and 2.

   ```sh
   koko zone 1 --window 41 --if-rev 68444:17 --json
   koko zone 2 --window 57 --if-rev 68444:18 --json
   ```

6. Verify.

   ```sh
   koko state
   ```

   Both windows are in workspace 2's `windows`, each with `placement` `"zone"` and `visibility` `"shown"`, Safari's `zoneNumber` 1 and Terminal's 2 (their `zone` holds the ids of those zones). The state says where koko put them; it cannot say they have finished moving. If one does not show, tell the owner.

7. Last, bring Safari forward. It takes the keyboard from your terminal, so nothing comes after it.

   ```sh
   koko focus 41 --if-rev 68444:19 --json
   ```

   The reply says `changed: false` and `focusOnly: true`, with the same revision: that is success.

Each `--if-rev` above is the `revision` of the reply just before it; in a real run, copy it from that reply.
