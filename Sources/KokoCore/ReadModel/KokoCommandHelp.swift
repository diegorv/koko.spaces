import Foundation

/// Offline help pages shared by explicit help requests and usage errors.
package enum KokoCommandHelp {
    private struct Page {
        let summary: String
        let usage: String
        let details: String
        let examples: String
        var isMutation: Bool { usage.contains("[options]") }

        var text: String {
            var result = "\(summary).\n\nUsage: koko \(usage)\n\n\(details)\n"
            if isMutation { result += "\n\(mutationOptions)\n" }
            result += "\nExamples:\n\(examples)\n"
            result +=
                "\nSee koko help protocol for replies and exit codes.\nSee koko help modes for mode restrictions.\n"
            return result
        }
    }

    private static let mutationOptions = """
        Options for mutations:
          --dry-run            Preview without changing the desk or settings
          --if-rev <revision>  Refuse if the desk revision has changed
          --json               Print the reply or error as one line of JSON
        """

    private static let groups: [(String, [String])] = [
        ("Inspect", ["state", "log", "ping"]),
        ("Workspaces", ["switch", "move-workspace", "swap", "new", "rename", "renumber", "delete"]),
        ("Windows and displays", ["send", "zone", "focus", "focus-display", "show-all"]),
        (
            "Layouts",
            [
                "templates", "template", "variant", "save", "variant-add", "variant-rename", "variant-delete", "seat",
                "unseat",
            ]
        ),
        ("App rules", ["rules", "rule-set", "rule-remove", "prefer"]),
        ("Display profiles", ["profile", "display-rule", "arrangement"]),
    ]

    package static var overview: String {
        var result = "koko - Control workspaces, windows and layouts.\n\nUsage: koko <command> [options]\n"
        for (title, commands) in groups {
            result += "\n\(title):\n"
            for command in commands {
                guard let page = pages[command] else { continue }
                result += "  \(command.padding(toLength: 18, withPad: " ", startingAt: 0)) \(page.summary)\n"
            }
        }
        result += "\n\(mutationOptions)\n"
        result += """

            Help:
              koko <command> --help   Usage, options and examples for one command
              koko help <command>    Same as <command> --help
              koko help protocol     JSON replies, revisions and exit codes
              koko help modes        Show all and build mode restrictions
              koko --version         Print this CLI's version and commit

            """
        return result
    }

    /// Nil means the topic is unknown, rather than silently showing the overview.
    package static func topic(_ name: String) -> String? {
        switch name {
        case "protocol": return protocolHelp + "\n"
        case "modes": return modesHelp + "\n"
        default: return pages[name]?.text
        }
    }

    /// Choose the requested command/topic page, or the overview for unknown input.
    package static func forArguments(_ arguments: [String]) -> String {
        if arguments.first == "help" {
            return arguments.dropFirst().first.flatMap(topic) ?? overview
        }
        return arguments.first.flatMap { pages[$0]?.text } ?? overview
    }

    private static let pages: [String: Page] = [
        "state": Page(
            summary: "Show displays, workspaces and windows as JSON",
            usage: "state [--offline]",
            details: """
                Read the live desk, including its revision, trust, readiness and focused
                display. The JSON includes windows, zones and variants and has its own
                schemaVersion.

                Each display's activeWorkspace is the id of the workspace it shows, not its
                number; activeWorkspaceNumber is that workspace's number. Likewise
                windows[].zone is a zone id; zoneNumber is the number of that zone in zones.
                Select by the numbers.

                visibility is koko's record, not a frame read. A window is on screen when its
                visibility is "shown" and leftAlone is false. Otherwise, unless it is leftAlone,
                it is parked, and its display is the display it was last on. A window of a
                hidden workspace that is leftAlone reads "shown", and a window that a failed
                restore left at its park point also reads "shown" though it is off screen.
                Under showingAll every window reads "shown". koko never parks or restores a
                leftAlone window.

                Each workspace's preferredDisplay is the slot its number prefers in the
                active profile, or null. It is part of the revision, so --if-rev guards it.

                With --offline, or when koko is not running, read the last saved state.json.
                The reply has source "file" and stderr explains the fallback. Saved data can
                lag the live desk, including delayed window-title updates. A live reply has
                source "live". If the running app does not answer within 5 seconds, exit 69
                without reading the file.
                """,
            examples: """
                  koko state
                  koko state --offline
                """),
        "log": Page(
            summary: "Print koko's recent event, request, error and lifecycle lines",
            usage: "log [--last <n>] [--category <name>] [--private] [--json]",
            details: """
                Read koko's own log files, ~/Library/Application Support/dev.diegorv.koko-spaces/
                events-AAAA-MM-DD.jsonl (one per UTC day), with no sudo, also when koko is not running. It holds the kept
                (notice, error and fault) lines of the events category (switches, sends, zones,
                hotkeys, URLs, HUD screens), the socket category (one per CLI request, and the
                socket's own lines), and effects (effect not carried out), trust, termination,
                runtime-state, bar-snapshot, variant-recovery, observing, app (the launch line
                naming the build), url, settings, hotkeys, mouse-tap and pointer. Files older
                than 30 days are removed, and the oldest go first past 100 MB.

                Each line prints as: <time, UTC, to the millisecond> <category> <level> <text>,
                oldest first.
                --last <n> prints the last n lines, after --category picks one category.
                --private adds each line's private part (names, paths, URLs, error text) as
                " | <private>", and keeps the "private" key with --json. --json prints each
                record as one line of JSON instead, with its run's sequence number as "seq".
                It prints and exits; it does not follow. A day file it cannot read is named on
                stderr and the others still print; lines that do not decode are counted on
                stderr as "skipped <n> unreadable lines". Exit 1 when there is no day file or
                none can be read.
                """,
            examples: """
                  koko log --last 20
                  koko log --category socket --last 5 --json
                  koko log --category effects --private
                """),
        "ping": Page(
            summary: "Check the running app and its revision",
            usage: "ping",
            details: """
                Print one line of JSON with the app version, pid, readiness, trust and
                revision. Exit 69 if koko is not running or does not respond.
                """,
            examples: """
                  koko ping
                """),
        "switch": Page(
            summary: "Show a workspace on a display",
            usage: "switch <workspace> [--display <display>] [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                Without --display, a workspace goes where it lives: a hidden one is shown on
                its own display, whatever display has the focus (its preferred display, else
                the display its last focused window is parked on, else the main display). A
                workspace a display shows stays there, and when another display shows it, the
                keyboard goes there; that switch acts on the focused display as the hotkey
                does, so build mode and the name prompt there end (the reply's ended names
                them). The mouse pointer never moves.

                Display: focused, main, a number 1-n in the order of koko state's displays
                (main first), or a key from koko state. Quote display keys because # starts
                a shell comment. With --display, show the workspace there and focus its front
                window. If another display already shows it, use koko move-workspace or koko
                swap to bring it here, or koko focus-display to focus it there.

                Refused during show all; run koko show-all --off first.
                """,
            examples: """
                  koko switch 3
                  koko switch 2 --display focused
                  koko switch "Mail" --display main --dry-run
                """),
        "move-workspace": Page(
            summary: "Move a workspace to a display",
            usage: "move-workspace <workspace> --display <display> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                Display: focused, main, a number 1-n in the order of koko state's displays
                (main first), or a key from koko state. Quote display keys because # starts
                a shell comment. --display is required, including with --dry-run.

                Hide the destination display's workspace and put the requested workspace
                there. If it was on another display, fill that display with the
                lowest-numbered hidden workspace that prefers it, else an empty one, else a
                new one. The reply messages identify the replacement, with " (new)" for a
                created one; the dry run's messages say it too. Use koko swap to exchange the
                two displays' workspaces instead. A hidden workspace works like switch.
                Focus moves to the destination's front window. If it already shows that
                workspace, nothing changes. Refused during show all.
                """,
            examples: """
                  koko move-workspace 2 --display main
                """),
        "swap": Page(
            summary: "Exchange workspaces between displays",
            usage: "swap <workspace> --display <display> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                Display: focused, main, a number 1-n in the order of koko state's displays
                (main first), or a key from koko state. Quote display keys because # starts
                a shell comment. --display is required, including with --dry-run.

                Exchange the requested workspace with the one on the destination display. The
                requested workspace must be shown; use koko move-workspace for a hidden one.
                Refused during show all.
                """,
            examples: """
                  koko swap 2 --display main
                """),
        "new": Page(
            summary: "Create and show a workspace",
            usage: "new [--name <name>] --display <display> [options]",
            details: """
                Display: focused, main, a number 1-n in the order of koko state's displays
                (main first), or a key from koko state. Quote display keys because # starts
                a shell comment. --display is required, including with --dry-run.

                Use the lowest free number from 1 to 9, or leave it unnumbered when all nine
                are taken. Use --name to set a name, otherwise use "Workspace n". Quote names
                with spaces. Blank names and names made only of digits are invalid. No name
                prompt or build mode opens. Refused during show all, or on another display
                while the build-mode name prompt is open.
                """,
            examples: """
                  koko new --name "Reading" --display focused
                """),
        "rename": Page(
            summary: "Rename a workspace",
            usage: "rename <workspace> <name> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                Quote names with spaces; use -- before a name starting with -. Blank names and
                names made only of digits are invalid. Workspace names can repeat; select
                duplicate names by id:<n>. No window moves.
                """,
            examples: """
                  koko rename 2 "Code"
                  koko rename 2 -- "-Notes"
                """),
        "renumber": Page(
            summary: "Change a workspace number",
            usage: "renumber <workspace> <n> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                Choose n from 1 to 9. The workspace that held n takes the old number, or
                becomes unnumbered if the target had none. A name "Workspace <old>" becomes
                "Workspace n", and the other workspace's default name follows its new number;
                a name you gave stays. App rules, preferred displays and variants kept by number
                follow the workspace. No window moves.
                """,
            examples: """
                  koko renumber 2 3
                """),
        "delete": Page(
            summary: "Delete a workspace and relocate its windows",
            usage: "delete <workspace> --yes --display <display> --into <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                Display: focused, main, a number 1-n in the order of koko state's displays
                (main first), or a key from koko state. Quote display keys because # starts
                a shell comment. --display is required, including with --dry-run.

                --into is required and names a different workspace, shown or hidden, that
                receives the windows. --yes confirms deletion; you may omit it with --dry-run.
                The reply messages list moved windows and removed app rules and
                preferred-display settings. A display showing the deleted workspace switches
                to its previous workspace if hidden, otherwise the lowest-numbered hidden one.
                --display decides only keyboard focus: focus follows that switch only when it
                happens on the named display. Refused during show all or if a display would
                have no workspace.
                """,
            examples: """
                  koko delete 3 --display focused --into 2 --dry-run
                  koko delete 3 --yes --display focused --into 2
                """),
        "send": Page(
            summary: "Move a window to a workspace",
            usage: "send <workspace> --window <key|front> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                --window is required. Use windows[].key from koko state to target a window
                without moving keyboard focus. --window front targets the focused display's
                front window, which may be your terminal; it follows hotkey focus behavior.
                Agents should use a key. This command takes no --display.

                A window key can target a shown or parked window and any workspace, including
                id:<n>. With --window front, the destination must have a number. Sending to a
                workspace on another display moves the window there; the reply messages
                identify the display. A send never changes a seat. Refused during show all.
                """,
            examples: """
                  koko state
                  koko send 2 --window 123 --dry-run
                  koko send 2 --window 123
                """),
        "zone": Page(
            summary: "Place a window in a zone",
            usage: "zone <n> --window <key|front> [--seat] [options]",
            details: """
                --window is required. Use windows[].key from koko state to target a window
                without moving keyboard focus. --window front targets the focused display's
                front window, which may be your terminal; it follows hotkey focus behavior.
                Agents should use a key. This command takes no --display.

                Use a zone number from 1. With a window key, use the window's own workspace
                layout; that workspace must be shown. With --window front, use the focused
                display's layout. Outside build mode, placement alone does not change seats;
                --seat also assigns the app to that zone in the active variant. Refused during
                show all.
                """,
            examples: """
                  koko state
                  koko zone 2 --window 123
                  koko zone 2 --window 123 --seat
                """),
        "focus": Page(
            summary: "Focus a window",
            usage: "focus <window-key> [options]",
            details: """
                Raise the window with windows[].key from koko state and activate its app on
                its own display. It must be shown; hidden-workspace windows and windows left
                alone are refused. During show all, every window is shown. This command takes
                no --display. Focus leaves your terminal, so run it last. Success reports
                changed false and focusOnly true; koko state cannot show whether the window
                came forward.
                """,
            examples: """
                  koko state
                  koko focus 123
                """),
        "focus-display": Page(
            summary: "Move keyboard focus to a display",
            usage: "focus-display <display> [options]",
            details: """
                Display: focused, main, a number 1-n in the order of koko state's displays
                (main first), or a quoted key from koko state.

                Focus that display's front window, or koko itself if there is none. No window
                moves and no mode ends, including show all and build mode. Focus leaves your
                terminal, so run it last. Success reports changed false and focusOnly true.
                """,
            examples: """
                  koko focus-display main
                """),
        "show-all": Page(
            summary: "Show all windows or restore the desk",
            usage: "show-all [--off] [options]",
            details: """
                Bring every window on screen. Use --off to restore the displays and focus the
                focused display's front window. Repeating the current state changes nothing.
                Refused during build mode. See koko help modes for commands allowed during
                show all.
                """,
            examples: """
                  koko show-all
                  koko show-all --off
                """),
        "templates": Page(
            summary: "List available templates as JSON",
            usage: "templates",
            details: """
                Print a JSON array with names and zones: built-in templates first, then your
                saved templates. Use koko template to apply one.
                """,
            examples: """
                  koko templates
                """),
        "template": Page(
            summary: "Apply a template to a workspace",
            usage: "template <name> --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Choose a template by name, case-insensitive; list them with koko templates.
                Arrange shown windows without entering build mode. Hidden windows take the new
                zones when shown. No windows are gathered. Refused during show all for a shown
                workspace. Zone ids change: read koko state again.
                """,
            examples: """
                  koko templates
                  koko template "Full" --workspace 2
                """),
        "variant": Page(
            summary: "Activate a workspace variant",
            usage: "variant <name|n> [--gather] --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Choose a variant by name or number from 1. Arrange shown windows without
                entering build mode; hidden windows take the new zones when shown. With
                --gather, gather one parked window for each seated app missing from the
                workspace, only from hidden workspaces. The reply messages list the gathered
                windows. --gather requires a shown workspace. Refused during show all for a
                shown workspace. Zone ids change: read koko state again.
                """,
            examples: """
                  koko variant 2 --workspace 3
                  koko variant 2 --gather --workspace 3
                """),
        "save": Page(
            summary: "Save a workspace layout as a template",
            usage: "save <name> [--overwrite] --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Save the workspace's zones for the current displays. Quote names with spaces;
                use -- before a name starting with -. Blank names are invalid. An existing
                name is refused unless --overwrite names one of your templates. Built-in
                templates cannot be overwritten. No window moves.
                """,
            examples: """
                  koko save "Code stack" --workspace 2
                  koko save "Code stack" --overwrite --workspace 2
                """),
        "variant-add": Page(
            summary: "Copy the active variant under a new name",
            usage: "variant-add <name> --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Copy the active variant's zones and seats, append it and make it active. No
                window moves and no build mode is needed. Quote names with spaces; use --
                before a name starting with -. Blank names and names made only of digits are
                invalid. A name already used in the workspace (any case) is refused.
                """,
            examples: """
                  koko variant-add "Reading" --workspace 2
                """),
        "variant-rename": Page(
            summary: "Rename a workspace variant",
            usage: "variant-rename <name|n> <new-name> --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Choose a variant by name or number from 1. It keeps its position. Quote names
                with spaces; use -- before a name starting with -. Blank names and names made
                only of digits are invalid. A name already used in the workspace (any case) is
                refused. No build mode is needed.
                """,
            examples: """
                  koko variant-rename 2 "Reading" --workspace 3
                """),
        "variant-delete": Page(
            summary: "Delete a workspace variant",
            usage: "variant-delete <name|n> --yes --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Choose a variant by name or number from 1. --yes confirms deletion; you may
                omit it with --dry-run. Deleting the active variant arranges windows by the
                first remaining variant, without gathering; read koko state again because zone
                ids change. Later variant numbers decrease by one. Refused when deleting the
                last variant, or the active variant of a shown workspace during show all. No
                build mode is needed.
                """,
            examples: """
                  koko variant-delete 2 --workspace 3 --dry-run
                  koko variant-delete 2 --yes --workspace 3
                """),
        "seat": Page(
            summary: "Assign an app to a variant zone",
            usage: "seat <bundle-id> <n> [--variant <name|n>] --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Match the bundle id exactly, including case, as windows[].bundleId reports it.
                koko does not validate the app. Use n from variants[].zones[].number.
                --variant selects a name or number from 1; otherwise use the active variant.
                Future windows go to that seat; koko variant --gather can bring a parked
                window there. No app opens, no window moves and no focus changes. Allowed
                during show all and build mode.
                """,
            examples: """
                  koko seat com.apple.Safari 2 --workspace 3
                  koko seat com.apple.Safari 2 --variant 1 --workspace 3
                """),
        "unseat": Page(
            summary: "Remove an app from a variant seat",
            usage: "unseat <bundle-id> [--variant <name|n>] --workspace <workspace> [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous. --workspace is
                required, including with --dry-run; it can name a shown or hidden workspace.
                This command takes no --display.

                Match the bundle id exactly, including case. --variant selects a name or
                number from 1; otherwise use the active variant. No window moves and no focus
                changes. Allowed during show all and build mode.
                """,
            examples: """
                  koko unseat com.apple.Safari --workspace 3
                """),
        "rules": Page(
            summary: "List app rules, preferred displays and display slots as JSON",
            usage: "rules",
            details: """
                Print appRules in Settings order (bundle id and workspace number), and the
                active profile's preferredDisplays by workspace number (slot). Rules that switch to the
                workspace include "switch": true. displays lists each connected display's key,
                its slot by the active profile (or "unclassified") and its UUID.
                """,
            examples: """
                  koko rules
                """),
        "rule-set": Page(
            summary: "Choose a workspace for new app windows",
            usage: "rule-set <bundle-id> <workspace> [--switch] [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                The workspace must have a number. Match the bundle id exactly, including case,
                as windows[].bundleId reports it. New windows join the workspace without
                switching or taking focus. With --switch, also switch to it on the display
                showing it, else its preferred display, else the focused one; the new window
                takes focus. Omitting --switch clears that behavior. Existing windows stay
                put; move them with koko send --window. A rule change writes settings without
                advancing the desk revision.
                """,
            examples: """
                  koko rule-set com.apple.Safari 3
                  koko rule-set com.apple.Safari 3 --switch
                """),
        "rule-remove": Page(
            summary: "Remove an app rule",
            usage: "rule-remove <bundle-id> [options]",
            details: """
                Match the bundle id exactly, including case. Remove the rule for future
                windows; existing windows stay put. A rule change writes settings without
                advancing the desk revision.
                """,
            examples: """
                  koko rule-remove com.apple.Safari
                """),
        "prefer": Page(
            summary: "Set or clear a workspace preferred display, by slot",
            usage: "prefer <workspace> <slot>|--clear [options]",
            details: """
                Workspace: a number 1-9, id:<n> from koko state, or a name (case-insensitive).
                Quote names with spaces. Use id:<n> when a name is ambiguous.

                The workspace must have a number. The slot is one of the active profile's:
                built-in, a slot of its rules (koko display-rule), or a connected display's
                slot from koko rules, matched without case. Quote slots with spaces. The
                preference is kept in the active profile; another profile keeps its own.
                --clear removes it. With no active profile it is refused.

                A monitor that arrives with no saved arrangement for the combination shows
                the lowest-numbered hidden workspace that prefers its slot, else an empty
                one, else a new one. --switch app rules and move-workspace replacement
                selection also use it, and so do a bar pill, ⌃⌥⌘ with a digit and koko switch
                without --display, which show a hidden workspace on its preferred display;
                koko switch --display never reads it. No window moves.
                Settings change without advancing the desk revision.
                """,
            examples: """
                  koko prefer 3 "externo 01"
                  koko prefer 3 --clear
                """),
        "profile": Page(
            summary: "List, add, remove or choose a display profile",
            usage: "profile list | add <name> | remove <name> | use <name> [options]",
            details: """
                A profile is a place you work in, with its own slot rules (koko display-rule).
                list prints the profiles and the active one as JSON. add starts a profile with
                no rules; use makes it the active profile, whose rules give each display its
                slot. Removing the active profile leaves none active. Removing a profile
                deletes its saved arrangements (koko arrangement). Names match without case.
                An unknown profile is a usage error (exit 2). No window moves.
                """,
            examples: """
                  koko profile add trabalho
                  koko profile use trabalho
                """),
        "display-rule": Page(
            summary: "Name a display's slot in a profile",
            usage:
                "display-rule list <profile> | add <profile> <slot> --name <text>|--uuid <uuid> | remove <profile> <slot> | add-uuid <profile> <slot> <uuid> | rename <profile> <slot> <new slot> [options]",
            details: """
                A rule names a slot, such as "externo 01", and matches a display whose name
                contains <text> (without case) or whose UUID is in its list. A UUID match wins
                over a name match; among equal matches, the rule created first. Two displays
                matching one rule are "externo 01#0" and "externo 01#1", left to right. The
                built-in panel is always "built-in". koko state and koko rules print each
                display's slot, or "unclassified" with its UUID to copy. One rule per slot:
                add-uuid adds a UUID to it. rename gives the rule a new slot name, and the
                profile's preferred displays and saved arrangements follow it; another rule's
                slot is refused. An unknown profile or slot is a usage error (exit 2).
                Changing the active profile's rules classifies the displays again; no window moves.
                """,
            examples: """
                  koko display-rule add trabalho "externo 01" --name DELL
                  koko display-rule add-uuid trabalho "externo 01" 37D8832A-2D66-02CA-B9F7-8F30A301B230
                  koko display-rule rename trabalho "externo 01" Mesa
                  koko display-rule list trabalho
                """),
        "arrangement": Page(
            summary: "Save and apply the desk for the active profile and monitors",
            usage:
                "arrangement list | show [<combination>] | save | apply [<combination>] | remove [<combination>] "
                + "[options]",
            details: """
                A combination is the slots of the connected displays, sorted and joined by
                commas, such as "built-in,externo 01" (an unclassified display by its key).
                save keeps, for the active profile and the connected combination, the workspace
                each slot shows and every workspace's zones and window placements, replacing
                what was saved there; a desk with no window is a usage error (exit 2). When that
                combination is connected again in that profile, koko applies it: each display
                shows its saved workspace, then the saved layouts; a deleted workspace is
                skipped and named on the HUD. A combination with nothing saved keeps what is on
                screen. apply does it now, for the connected combination only; remove forgets
                one. list prints every profile's saved arrangements as JSON, each with savedAt,
                the UTC time of its save (null for one saved before koko kept it); koko state's
                arrangement says whether the connected combination has one. show prints one of
                the active profile's, the connected combination's by default, as JSON: the
                workspace each slot shows, and each saved workspace's zones and window
                placements, named as they are now (null for what was deleted since). No active
                profile is refused; a combination with nothing saved is a usage error (exit 2).
                """,
            examples: """
                  koko arrangement save
                  koko arrangement show
                  koko arrangement apply
                  koko arrangement remove "built-in,externo 01"
                """),
    ]

    private static let protocolHelp = """
        Protocol and scripting

        Revisions:
          Read koko state or koko ping, then pass its exact revision to --if-rev.
          It holds while the desk is the one that revision saw, also after a change
          undone since; otherwise the reply is revision_conflict, exit 5. This guards
          the desk, not inferred focus or every settings change. Prefer window keys,
          workspace ids and display keys.
          conflict.changed lists what differs, as "displays", "showingAll",
          "ready", "workspaces", "workspace:id:<id>" and that with .windows,
          .zones or .variants; null when koko cannot tell (another run's
          revision, a malformed one, or one older than the last 32).

        Output:
          Mutations print nothing on success unless --json is present. With --json,
          stdout contains the reply or error as one line of JSON. Usage errors also
          print command help on stderr. state, ping, templates and rules already
          print JSON and do not take --json. A CLI/app version mismatch warns on stderr.

        Reply fields:
          display
            For workspace-scoped commands, the display showing the target workspace,
            or null when hidden.

          acted
            Targets resolved from the desk, including with --dry-run. Only applicable
            keys appear; show-all, focus-display and rule commands return acted {}.
            Check these fields to confirm the target:
            acted.workspace {id, name, number}: the selected or newly created workspace,
              the send destination, or the window's own workspace for zone.
            acted.window {app, key}: the window for send, zone or focus, including
              --window front; app is its bundle id.
            acted.variant {name, number}: the variant changed by a variant command,
              seat, unseat or zone --seat; for variant-add, the newly created variant.

          ended
            Modes and prompts ended by the command, in this order: showAll, buildMode,
            namePrompt, templatePrompt, variantPrompt. [] means none. With --dry-run,
            lists the ones that would end.

          changed
            True when the revision moved, settings were written or ended is not empty.

          focusOnly
            True when only keyboard focus changed: focus and focus-display can succeed
            with changed false and focusOnly true.

          messages
            Details such as replacement workspaces, gathered windows, or the display
            receiving a sent window.

        Exit codes:
          0   Success
          1   State file missing or unreadable
          2   Invalid usage
          3   Unknown or ambiguous workspace, display, window, zone, template or variant
          4   Not trusted, not ready, refused or shutting down
          5   Revision conflict
          69  App not running, not responding, protocol mismatch or socket path too long

        See koko <command> --help for usage and examples; koko help modes for mode rules.
        """

    private static let modesHelp = """
        Show all and build mode

        During show all, switch, move-workspace, swap, send, zone, new and
        delete are refused, as are template, variant and a variant-delete of the
        active variant for a workspace a display shows: they would move windows.
        The error says show all is on; run koko show-all --off first. focus,
        focus-display, rename, renumber, save, the rule commands, seat, unseat
        and the other variant commands go ahead. ⌃⌥⌘0 toggles show all, and the
        hotkeys and menu rows that switch still end it.

        Build mode ends only by ⌃⌥⌘M, Esc, the panel's Done, a switch on the
        build display (its own workspace included), or a move, swap or delete
        that changes the workspace the build display shows; a command on
        another display leaves it and its name prompt alone. While
        building, koko show-all is refused, and while the name prompt of ⌃⌥⌘N is
        open, koko new on another display is refused. The error says build mode
        is on; finish it first (⌃⌥⌘M).

        See koko <command> --help for usage and examples.
        """
}
