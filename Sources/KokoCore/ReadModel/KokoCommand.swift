import Foundation

/// The `koko` command line as a pure function: the arguments, a reader of
/// `state.json`, the app-name lookup, the client's own version and a way to
/// ask the running app in, what to print and the exit status out. The
/// executable only does the I/O. It reads, never writes.
package enum KokoCommand {
    /// What the process prints on standard output and standard error, and its exit status.
    package struct Outcome: Equatable, Sendable {
        package let output: String
        package let error: String
        package let status: Int32
    }

    package static let help = """
        usage: koko state [--offline]
               koko ping
               koko switch <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]
               koko move-workspace <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]
               koko swap <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]
               koko send <workspace> --window <key|front> [--dry-run] [--if-rev <revision>] [--json]
               koko zone <n> --window <key|front> [--seat] [--dry-run] [--if-rev <revision>] [--json]
               koko focus <window-key> [--dry-run] [--if-rev <revision>] [--json]
               koko focus-display <display> [--dry-run] [--if-rev <revision>] [--json]
               koko rename <workspace> <name> [--dry-run] [--if-rev <revision>] [--json]
               koko renumber <workspace> <n> [--dry-run] [--if-rev <revision>] [--json]
               koko delete <workspace> --yes --display <display> --into <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko show-all [--off] [--dry-run] [--if-rev <revision>] [--json]
               koko new [--name <name>] --display <display> [--dry-run] [--if-rev <revision>] [--json]
               koko templates
               koko template <name> --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko variant <name|n> [--gather] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko save <name> [--overwrite] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko variant-add <name> --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko variant-rename <name|n> <new-name> --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko variant-delete <name|n> --yes --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko seat <bundle-id> <n> [--variant <name|n>] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko unseat <bundle-id> [--variant <name|n>] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]
               koko rules
               koko rule-set <bundle-id> <workspace> [--switch] [--dry-run] [--if-rev <revision>] [--json]
               koko rule-remove <bundle-id> [--dry-run] [--if-rev <revision>] [--json]
               koko prefer <workspace> <display>|--clear [--dry-run] [--if-rev <revision>] [--json]
               koko --version

        Prints koko's desk as JSON for agents and scripts: the displays and the
        workspace each display shows and, per workspace, its number, name, windows
        (app, bundle id, display, title), zones, variants and where each window goes
        (a zone, or free). The JSON has its own schemaVersion; it is not the runtime
        state file, whose shape can change.

        koko state asks the running koko first: its source is "live", with the
        revision, trust, readiness and focused display. When koko is not running, or
        with --offline, it reads state.json in koko's Application Support folder
        instead, never writing anything: its source is "file".
        When koko is not running, this is the desk as koko last saw it.
        A line on standard error then says so. A "file" desk can lag the live desk
        by one delayed write: koko writes a change of window titles alone a few
        seconds late. When koko does not answer within 5 seconds, koko state exits
        69 and reads no file.

        koko ping asks the running app for its version, pid, readiness, trust and
        revision, and prints its reply as one line of JSON; 69 means koko is not
        running or not responding. koko --version prints this koko's version and
        build.

        koko switch shows a workspace on a display, as ⌃⌥⌘ and a digit does. The
        workspace is a number 1-9, id:<n> as koko state prints it, or a name (any
        case). --display is required; focused names the display a hotkey acts on.
        The display is focused, main, 1-n in reading order, or a key as koko state
        prints it; quote a key, since # starts a comment in zsh. A workspace another
        display shows is refused: koko move-workspace or koko swap brings it to this
        display, and koko focus-display goes to the display that shows it, as the
        hotkey does. --dry-run says whether the desk would change and moves nothing.
        --if-rev refuses the switch when the desk's revision is no longer the one
        given. Success prints nothing; --json prints the reply, or the error, as one
        line of JSON.

        koko move-workspace puts a workspace on a display; --display is required,
        even with --dry-run, and focused is accepted. The workspace that display
        showed is hidden. When another display showed the workspace, that display
        then shows the lowest-numbered hidden workspace that prefers it (koko
        prefer), else an empty one, else a new one, and the reply's messages say
        which. When no display shows it, the display switches to it, as koko switch
        does. Both move the keyboard to that display's front window. When the
        display already shows it, nothing changes and the reply says changed false.
        The reply's display is the display named, and focusOnly is false. It takes
        --dry-run, --if-rev and --json as koko switch does.

        koko swap puts a workspace on a display and the workspace that display
        showed on the display it left; --display is required. A workspace no display
        shows is refused: use koko move-workspace. It takes --dry-run, --if-rev and
        --json as koko switch does.

        koko send moves a window to a workspace, as ⌃⌥⌘⇧ and a digit does; the
        workspace is chosen as for koko switch. koko zone puts a window in zone n, as
        ⌃⌥⌘ and F-n does. --window is required.
        With --window <key> (windows[].key in koko state) they act on that window,
        shown or parked, and move no keyboard focus: send takes any workspace, id:<n>
        included, and zone uses the layout of the window's own workspace, which a
        display must show. --window front names the front window of the focused
        display, the one the hotkeys act on: the window koko last saw focused there,
        which from a terminal koko tracks is the terminal's own window. send then
        needs a workspace with a number, zone uses the focused display's layout, the
        keyboard moves as after the hotkey, and both are refused with no front
        window. Agents should name a key. Neither takes --display. Both take
        --dry-run, --if-rev and --json as koko switch does. Outside build mode
        koko zone only places the window, as the hotkey does, and no seat changes;
        with --seat it also seats the window's app in that zone of the active
        variant. A send never changes a seat.

        koko focus raises the window with that key (windows[].key in koko state)
        and activates its app, on the window's own display; it takes no --display.
        It moves the keyboard away from your terminal, so run it last. The window
        must be shown: a window left alone, or one of a workspace no display shows,
        is refused (during show all every window is shown). The reply says
        changed false and focusOnly true: that is success. koko state cannot show
        whether the window came forward. It takes --dry-run, --if-rev and --json
        as koko switch does.

        koko focus-display moves the keyboard to a display: its front window is
        focused, as after a switch to the workspace it shows, or koko itself when it
        shows no window. The display is a selector as for --display, given as the
        operand. No window moves and nothing ends, show all and build mode
        included. It moves the keyboard away from your terminal, so run it last.
        The reply says changed false and focusOnly true, with the display: that is
        success. It takes --dry-run, --if-rev and --json as koko switch does.

        koko rename gives a workspace a new name; quote a name with spaces, and put
        -- before a name that starts with -. A blank name, or one of digits only
        (3, 12), is a usage error. Two workspaces may share a name, and a name
        selector then answers ambiguous: use id:<n>. koko delete deletes a
        workspace. --into is required and names the workspace its windows join,
        shown or hidden, never the deleted one; the reply's messages say how many
        windows moved there. A display that shows the deleted workspace switches
        to its previous workspace when no display shows that one, else to the
        lowest-numbered hidden one. The app rules and preferred display kept by
        its number are removed, and the messages list them. --display is
        required and decides only the keyboard:
        when it is the display that switches, the switch takes the keyboard as
        koko switch does; otherwise the keyboard stays. focused names the display
        a hotkey acts on. --yes stands for the confirmation koko's menu asks for.
        Without --yes, delete is a usage error unless it is a --dry-run. Without
        --into it is a usage error, also with --dry-run. koko refuses a delete
        that would leave a display with no workspace. koko show-all brings
        every window on screen, as the menu's Show all does; run again during show
        all, it replies changed false. To leave show all, use koko show-all --off:
        every display is put back and the keyboard goes to the focused display's
        front window; outside show all it replies changed false. All three take
        --dry-run, --if-rev and --json as koko switch does; only delete takes
        --display.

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

        koko renumber gives a workspace number n, 1-9, as ⌃⌥⌘→ and ⌃⌥⌘← do one step
        at a time. The workspace that held n takes the old number, or none when the
        workspace had none; a name "Workspace <old>" becomes "Workspace n", and
        the app rules, preferred displays and variants kept by number follow the
        workspace. No window moves. The reply's messages say what changed; the
        number it has already replies changed false. It takes no --display, and
        --dry-run, --if-rev and --json as koko switch does.

        koko new creates a workspace and shows it at once on a display, as a switch
        to it would, with no name prompt and no build mode. --display is required;
        focused names the display a hotkey acts on. It takes the lowest free number
        from 1 to 9, or none when all nine are taken, and the name given, else
        "Workspace n"; a blank --name, or one of digits only, is a usage error, as
        for rename. The reply's workspace holds its id, number and name; with
        --dry-run, the ones it would get. It takes --dry-run, --if-rev and --json
        as koko switch does.

        koko templates prints the templates as a JSON array, the built-in ones
        first, then yours, each with its name and zones. koko template applies a
        template (its name in any case) to a workspace, and koko variant makes a
        variant of a workspace, by its number from 1 or its name, the active one.
        For a workspace a display shows, both arrange its windows there as the
        build-mode panel does, with no build mode, and are refused during show
        all (see koko show-all); for a hidden workspace, its windows take the new
        zones the next time it is shown, and no window moves. Neither gathers:
        with --gather, koko variant then gathers, for each app the variant seats
        and the workspace has no window of, one parked window of it from a hidden
        workspace (never from the one another display shows) into its seat, and
        the reply's messages list each one as gathered window <key> (<app>) from
        <workspace>; --gather of a hidden workspace is refused.
        Zone ids change: read koko state again.
        koko save saves the zones of a workspace, for the current displays, as a
        template of yours; a name a template has is refused, unless --overwrite
        names one of yours (a built-in one never is). It moves no window, and the
        reply says changed.

        These three and the variant and seat commands below act on a workspace:
        --workspace is required, even with --dry-run, and is chosen as for koko
        switch (a number 1-9, id:<n> or a name), shown on any display or hidden.
        They take no --display. The reply's display is the display that shows the
        workspace, null when it is hidden. All take --dry-run, --if-rev and --json
        as koko switch does.

        koko variant-add adds a copy of the active variant of the workspace, with
        its zones and seats, last under the name given; it
        becomes the active one and no window moves. koko variant-rename gives a
        variant, by its number from 1 or its name, a new name; it keeps its place.
        A blank name, or one of digits only (2, 12), is a usage error; one another
        variant of the workspace has (any case) is refused. koko variant-delete
        deletes a variant; without --yes it is a usage error unless it is a
        --dry-run. Deleting the active variant arranges the windows by the first
        one left and gathers nothing (zone ids change: read koko state again),
        and the numbers after a deleted variant go down by one. None needs build
        mode.

        koko seat seats an app, by its bundle id (matched exactly, as
        windows[].bundleId prints it; koko does not check it), in zone n of a
        variant of the workspace: the active variant, or the one --variant names
        by its number from 1 or its name; acted.variant names it. n is
        the zone's number in that variant, as variants[].zones[].number prints it.
        The app's next window goes there, and koko variant --gather gathers a
        parked window of it. Nothing opens, no window moves and nothing is focused;
        show all and build mode do not refuse it. koko unseat removes the app's
        seat in that variant.

        koko rules prints the app rules and the preferred displays as JSON: appRules
        in the Settings window's order, each a bundle id and a workspace number, and
        preferredDisplays by workspace number, each a display key; a --switch rule
        has "switch": true. koko rule-set makes the new windows of an app join a
        workspace without switching any display or taking the keyboard: a new
        window goes to the display that shows the workspace, or is parked with it
        when it is hidden, and the HUD says "<app> opened in <workspace>". With
        --switch the rule also switches a display to the workspace (the one that
        shows it, else its preferred display, else the focused one) and the window
        takes the keyboard; rule-set without --switch clears it. The bundle id is
        matched exactly, case included, as koko state prints it (windows[].bundleId).
        koko rule-remove drops the app's rule. koko prefer sets the display a
        workspace prefers (pass its key: an ordinal changes with the arrangement),
        and --clear removes it. Only a --switch rule reads a preferred display, and
        koko move-workspace when it fills the display a workspace left. The
        workspace must have a number. A rule moves no window already open: move
        those with koko send --window. The reply says changed, and the revision
        stays. All three take --dry-run, --if-rev and --json as koko switch does.

        Every mutation's reply has acted: what it acted on, as koko read the desk
        for it, --dry-run included. acted.workspace {id, name, number} is the
        workspace named (switch, move-workspace, swap, rename, renumber, delete), the one
        created (new), the one --workspace named (template, variant, save, variant-add, variant-rename, variant-delete, seat, unseat),
        a send's target or the window's own for zone. acted.window {app, key} is
        the window send, zone and focus acted on, --window front included, with its
        bundle id. acted.variant {name, number} is the variant the variant
        commands, seat, unseat and zone --seat changed; for variant-add, the new one. A key is
        there only when it applies: show-all, focus-display and the rule commands
        reply acted {}. Read acted to check the target. A send to a workspace
        another display shows moves the window there, and the reply's messages say
        which display.

        Every mutation's reply has ended: the modes and prompts the command ended,
        in this order, from showAll, buildMode, namePrompt, templatePrompt and
        variantPrompt, [] when none; with --dry-run, the ones it would end. changed
        is true when the revision moved, the settings were written or ended is not
        empty. focusOnly is true only when the command moved the focus and nothing
        else changed: koko focus and koko focus-display.

        Exit status: 0 done or printed, 1 no state file or one that cannot be read,
        2 usage, 3 no such workspace, display, zone, template or variant, or an
        ambiguous name, 4 koko is not trusted, not ready, refused or shutting down,
        5 the revision changed, 69 koko is not running (for a command that needs
        it), not responding, or speaks another protocol.

        """

    /// `readStateFile` gives the bytes of `state.json`, nil when there is no
    /// file; it is called only for `koko state`. `stateFilePath` names the
    /// file in messages. `ask` sends a request to the running app; it is
    /// called only for a command the app answers. `version` is this client's
    /// own build, for `--version` and the warning when koko runs another build.
    package static func run(
        arguments: [String], stateFilePath: String, readStateFile: () throws -> Data?,
        appName: (BundleID) -> String?, version: AppVersion, ask: (CommandRequest) -> CommandTransportResult
    ) -> Outcome {
        switch CommandParser.parse(arguments) {
        case .help:
            return Outcome(output: help, error: "", status: 0)
        case .usage(let problem):
            let output = arguments.contains("--json") ? problem.map { clientError(code: "usage", message: $0) } : nil
            return Outcome(
                output: output ?? "", error: (problem.map { "koko: \($0)\n\n" } ?? "") + help, status: 2)
        case .offline(.state):
            return state(path: stateFilePath, readStateFile: readStateFile, appName: appName)
        case .offline(.version):
            return Outcome(output: "koko \(version.wireText ?? "unknown")\n", error: "", status: 0)
        case .socket(.state, _):
            return liveState(
                ask(.state), path: stateFilePath, readStateFile: readStateFile, appName: appName, version: version)
        case .socket(let request, let json):
            return answer(ask(request), version: version, json: json)
        }
    }

    /// The live read model, or the file's when koko is not running. Every
    /// other answer is the reply's own outcome and reads no file: a hung or
    /// mismatched koko is running, so the file would look like a stale desk.
    private static func liveState(
        _ result: CommandTransportResult, path: String, readStateFile: () throws -> Data?,
        appName: (BundleID) -> String?, version: AppVersion
    ) -> Outcome {
        guard result == .notRunning else { return answer(result, version: version, json: false) }
        let file = state(path: path, readStateFile: readStateFile, appName: appName)
        guard file.status == 0 else { return file }
        return Outcome(
            output: file.output,
            error: "koko: koko is not running, so this is the desk from \(path) as koko last saw it\n", status: 0)
    }

    /// What `result` prints. With `json`, standard output gets one JSON
    /// object whatever happened: the reply, or for an error decided here
    /// with no reply to print, `clientError(code:message:)`.
    private static func answer(_ result: CommandTransportResult, version: AppVersion, json: Bool) -> Outcome {
        let status = result.exitStatus
        func decidedHere(_ code: String, _ message: String, warning: String = "") -> Outcome {
            Outcome(
                output: json ? clientError(code: code, message: message) : "",
                error: warning + "koko: \(message)\n", status: status)
        }
        switch result {
        case .notRunning:
            return decidedHere("not_running", "koko is not running")
        case .notResponding:
            return decidedHere("not_responding", "koko is not responding")
        case .pathTooLong(let path):
            return decidedHere("path_too_long", "socket path too long: \(path)")
        case .reply(let reply):
            // The output and the status stay the same; a build with no
            // version of its own has nothing to compare.
            var warning = ""
            if let own = version.wireText, reply.app != own {
                warning = "koko: warning: koko \(reply.app) is running, and this is koko \(own)\n"
            }
            let line: String
            do {
                line = String(decoding: try reply.line(), as: UTF8.self) + "\n"
            } catch {
                return Outcome(output: "", error: "koko: cannot encode the reply: \(error)\n", status: 69)
            }
            switch reply.outcome {
            case .ping:
                return Outcome(output: line, error: warning, status: status)
            case .state(let model):
                return Outcome(output: model + "\n", error: warning, status: status)
            case .templates(let templates):
                return pretty(templates, named: "templates", warning: warning, status: status)
            case .rules(let rules):
                return pretty(rules, named: "rules", warning: warning, status: status)
            case .mutation:
                return Outcome(output: json ? line : "", error: warning, status: status)
            case .failure(let failure, _) where reply.protocolVersion != CommandProtocol.version:
                // Its shape is not this client's, so it is not printed as a reply.
                return decidedHere(failure.code.rawValue, failure.message, warning: warning)
            case .failure(let failure, _):
                return Outcome(output: json ? line : "", error: warning + "koko: \(failure.message)\n", status: status)
            }
        }
    }

    /// What a read that prints JSON of its own prints: `value` pretty-printed
    /// with sorted keys and a trailing newline, as the encoder gives it.
    private static func pretty(
        _ value: some Encodable, named name: String, warning: String, status: Int32
    ) -> Outcome {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let text = String(decoding: try encoder.encode(value), as: UTF8.self)
            return Outcome(output: text + "\n", error: warning, status: status)
        } catch {
            return Outcome(output: "", error: "koko: cannot encode the \(name): \(error)\n", status: 69)
        }
    }

    /// The error object printed for an error the client decides with no
    /// reply from koko, as one line: no `app`, `protocol` or `revision`.
    private static func clientError(code: String, message: String) -> String {
        struct Printed: Encodable {
            struct Body: Encodable {
                let choices: [String]
                let code: String
                let message: String
            }

            let error: Body
            let ok: Bool
        }
        let printed = Printed(error: Printed.Body(choices: [], code: code, message: message), ok: false)
        return (try? CommandProtocol.encode(printed)).map { String(decoding: $0, as: UTF8.self) + "\n" } ?? ""
    }

    private static func state(
        path: String, readStateFile: () throws -> Data?, appName: (BundleID) -> String?
    ) -> Outcome {
        let data: Data?
        do {
            data = try readStateFile()
        } catch {
            return failure("koko: cannot read \(path): \(error.localizedDescription)")
        }
        guard let data else { return failure("koko: no runtime state at \(path); koko has not run yet") }
        let state: WorkspaceState
        do {
            state = try RuntimeStateCodec.decode(data)
        } catch {
            return failure("koko: cannot decode \(path): \(error)")
        }
        do {
            let json = try ReadModel(state: state, appName: appName).encoded()
            return Outcome(output: String(decoding: json, as: UTF8.self) + "\n", error: "", status: 0)
        } catch {
            return failure("koko: cannot encode the read model: \(error)")
        }
    }

    private static func failure(_ message: String) -> Outcome {
        Outcome(output: "", error: message + "\n", status: 1)
    }
}
