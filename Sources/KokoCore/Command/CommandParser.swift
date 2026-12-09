import Foundation

/// Classifies the `koko` arguments before any I/O, so help, usage errors
/// and `--version` work with koko closed.
///
/// Every display-scoped command (`move-workspace`, `swap`, `delete`, `new`)
/// requires `--display`, with a dry run too: the focused display is
/// inferred and `--if-rev` does not guard it, so the CLI names it
/// (`--display focused`). Only the parser requires it: `CommandRequest`'s
/// `display` stays optional, and the resolver still reads nil as `focused`,
/// for requests the Engine and the tests build directly. `switch` takes
/// `--display` but needs none: without it the workspace goes where it is
/// shown, or to its own display (ADR-0017), which the focused display does
/// not decide either. Every
/// workspace-scoped command (`template`, `variant`, `save`, `variant-add`,
/// `variant-rename`, `variant-delete`, `seat`, `unseat`) requires
/// `--workspace` instead, also with a dry run, and refuses `--display`:
/// it acts on that workspace whether a display shows it or not.
package enum CommandParser {
    package enum Parsed: Equatable, Sendable {
        /// Print the help on standard output and exit 0.
        case help
        /// Print the problem, if any, and the help on standard error, and exit 2.
        case usage(problem: String?)
        /// Answered without the running app.
        case offline(Offline)
        /// Asked of the running app over the socket. `json` prints the reply
        /// on standard output.
        case socket(CommandRequest, json: Bool)
    }

    package enum Offline: Equatable, Sendable {
        /// `koko state --offline`: the read model of `state.json`.
        case state
        /// `koko --version`: the client's own build.
        case version
        /// `koko log`: the last `last` records of the event log (all of them
        /// when nil), of one `category` or every one; `json` prints each as its
        /// line; `showsPrivate` prints each record's private part too.
        case log(last: Int?, category: EventLogRecord.Category?, json: Bool, showsPrivate: Bool)
    }

    package static func parse(_ arguments: [String]) -> Parsed {
        if arguments.first == "help", arguments.count > 1 {
            guard arguments.count == 2 else {
                return .usage(problem: "help takes one command or topic")
            }
            let topic = arguments[1]
            guard topic == "--help" || topic == "-h" || KokoCommandHelp.topic(topic) != nil else {
                return .usage(problem: "unknown help topic: \(topic)")
            }
            return .help
        }
        switch arguments.first {
        case "switch": return parseSwitch(Array(arguments.dropFirst()))
        case "move-workspace": return parseMoveWorkspace(Array(arguments.dropFirst()))
        case "swap": return parseSwap(Array(arguments.dropFirst()))
        case "send": return parseSend(Array(arguments.dropFirst()))
        case "zone": return parseZone(Array(arguments.dropFirst()))
        case "focus": return parseFocus(Array(arguments.dropFirst()))
        case "focus-display": return parseFocusDisplay(Array(arguments.dropFirst()))
        case "rename": return parseRename(Array(arguments.dropFirst()))
        case "renumber": return parseRenumber(Array(arguments.dropFirst()))
        case "delete": return parseDelete(Array(arguments.dropFirst()))
        case "show-all": return parseShowAll(Array(arguments.dropFirst()))
        case "new": return parseNew(Array(arguments.dropFirst()))
        case "template": return parseTemplate(Array(arguments.dropFirst()))
        case "variant": return parseVariant(Array(arguments.dropFirst()))
        case "save": return parseSave(Array(arguments.dropFirst()))
        case "rules": return parseRules(Array(arguments.dropFirst()))
        case "rule-set": return parseRuleSet(Array(arguments.dropFirst()))
        case "rule-remove": return parseRuleRemove(Array(arguments.dropFirst()))
        case "prefer": return parsePrefer(Array(arguments.dropFirst()))
        case "variant-add": return parseVariantAdd(Array(arguments.dropFirst()))
        case "variant-rename": return parseVariantRename(Array(arguments.dropFirst()))
        case "variant-delete": return parseVariantDelete(Array(arguments.dropFirst()))
        case "seat": return parseSeat(Array(arguments.dropFirst()))
        case "unseat": return parseUnseat(Array(arguments.dropFirst()))
        case "log": return parseLog(Array(arguments.dropFirst()))
        case "profile": return parseProfile(Array(arguments.dropFirst()))
        case "display-rule": return parseDisplayRule(Array(arguments.dropFirst()))
        case "arrangement": return parseArrangement(Array(arguments.dropFirst()))
        default: break
        }
        return switch arguments {
        case ["--help"], ["-h"], ["help"], ["state", "--help"], ["state", "-h"], ["ping", "--help"], ["ping", "-h"],
            ["templates", "--help"], ["templates", "-h"]:
            .help
        case ["state"]: .socket(.state, json: false)
        case ["templates"]: .socket(.templates, json: false)
        case ["state", "--offline"]: .offline(.state)
        case ["--version"]: .offline(.version)
        case ["ping"]: .socket(.ping, json: false)
        case []: .usage(problem: nil)
        default: .usage(problem: "unknown arguments: \(arguments.joined(separator: " "))")
        }
    }

    /// `switch <workspace> [--display <display>] [--dry-run] [--if-rev <revision>] [--json]`,
    /// the flags in any order.
    private static func parseSwitch(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "switch", valueFlags: ["--display", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "switch needs a workspace")
        case 1: break
        default: return .usage(problem: "switch takes one workspace: \(flags.operands.joined(separator: " "))")
        }
        let request = CommandRequest.switch(
            workspace: flags.operands[0], display: flags.values["--display"], isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `move-workspace <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]`,
    /// the flags in any order. `--display` names what the command means, so
    /// unlike `delete`'s `--yes`, a dry run needs it too.
    private static func parseMoveWorkspace(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "move-workspace", valueFlags: ["--display", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "move-workspace needs a workspace")
        case 1: break
        default: return .usage(problem: "move-workspace takes one workspace: \(flags.operands.joined(separator: " "))")
        }
        guard let display = flags.values["--display"] else {
            return .usage(problem: "move-workspace needs --display")
        }
        let request = CommandRequest.moveWorkspace(
            workspace: flags.operands[0], display: display, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `swap <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]`,
    /// the flags in any order, `--display` required as for `move-workspace`.
    private static func parseSwap(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "swap", valueFlags: ["--display", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "swap needs a workspace")
        case 1: break
        default: return .usage(problem: "swap takes one workspace: \(flags.operands.joined(separator: " "))")
        }
        guard let display = flags.values["--display"] else { return .usage(problem: "swap needs --display") }
        let request = CommandRequest.swap(
            workspace: flags.operands[0], display: display, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `send <workspace> --window <key|front> [--dry-run] [--if-rev <revision>] [--json]`.
    private static func parseSend(_ arguments: [String]) -> Parsed {
        if let parsed = helpOrDisplay(arguments, command: "send") { return parsed }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "send", valueFlags: ["--window", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "send needs a workspace")
        case 1: break
        default: return .usage(problem: "send takes one workspace: \(flags.operands.joined(separator: " "))")
        }
        let window: Int?
        switch windowKey(flags, command: "send") {
        case .success(let key): window = key
        case .failure(let problem): return .usage(problem: problem.text)
        }
        let request = CommandRequest.send(
            workspace: flags.operands[0], window: window, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `zone <n> --window <key|front> [--seat] [--dry-run] [--if-rev <revision>] [--json]`,
    /// `n` a whole number of 1 or more written as plain digits. There is no
    /// upper cap: only the app knows how many zones the layout has.
    private static func parseZone(_ arguments: [String]) -> Parsed {
        if let parsed = helpOrDisplay(arguments, command: "zone") { return parsed }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "zone", valueFlags: ["--window", "--if-rev"], acceptsSeat: true) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "zone needs a zone number")
        case 1: break
        default: return .usage(problem: "zone takes one zone number: \(flags.operands.joined(separator: " "))")
        }
        let operand = flags.operands[0]
        guard let number = wholeNumber(operand) else {
            return .usage(problem: "zone needs a zone number of 1 or more: \(operand)")
        }
        let window: Int?
        switch windowKey(flags, command: "zone") {
        case .success(let key): window = key
        case .failure(let problem): return .usage(problem: problem.text)
        }
        let request = CommandRequest.zone(
            number: number, window: window, seats: flags.isSeating, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `focus <window-key> [--dry-run] [--if-rev <revision>] [--json]`, the
    /// key a whole number of 1 or more, as for `--window`. It takes no
    /// `--display`: the window's own display is used.
    private static func parseFocus(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "focus", valueFlags: ["--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "focus needs a window key")
        case 1: break
        default: return .usage(problem: "focus takes one window key: \(flags.operands.joined(separator: " "))")
        }
        let operand = flags.operands[0]
        guard let key = wholeNumber(operand) else {
            return .usage(problem: "focus needs a window key of 1 or more: \(operand)")
        }
        let request = CommandRequest.focus(window: key, isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `focus-display <display> [--dry-run] [--if-rev <revision>] [--json]`,
    /// the display any selector `--display` takes, given as the operand, so
    /// it is never the focused display by default.
    private static func parseFocusDisplay(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "focus-display", valueFlags: ["--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "focus-display needs a display")
        case 1: break
        default: return .usage(problem: "focus-display takes one display: \(flags.operands.joined(separator: " "))")
        }
        let request = CommandRequest.focusDisplay(
            display: flags.operands[0], isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `rename <workspace> <name> [--dry-run] [--if-rev <revision>] [--json]`.
    /// A name that is blank, digits only or shaped like `id:<n>` once trimmed
    /// is refused here; any other name is sent as typed, and the core trims
    /// it. After `--`, a name that starts with `-`, even `--help`, is a name.
    private static func parseRename(_ arguments: [String]) -> Parsed {
        let options = arguments.prefix { $0 != "--" }
        if options.contains("--help") || options.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "rename", valueFlags: ["--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "rename needs a workspace")
        case 1: return .usage(problem: "rename needs a name")
        case 2: break
        default:
            return .usage(problem: "rename takes a workspace and a name: \(flags.operands.joined(separator: " "))")
        }
        let name = flags.operands[1]
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .usage(problem: "rename needs a name")
        }
        if let problem = workspaceNameProblem(name) { return .usage(problem: problem) }
        let request = CommandRequest.rename(
            workspace: flags.operands[0], name: name, isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `renumber <workspace> <n> [--dry-run] [--if-rev <revision>] [--json]`,
    /// `n` a workspace number, 1 to 9 in plain digits. It takes no
    /// `--display`: the number belongs to the workspace, not to a display.
    private static func parseRenumber(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "renumber", valueFlags: ["--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "renumber needs a workspace")
        case 1: return .usage(problem: "renumber needs a number")
        case 2: break
        default:
            return .usage(problem: "renumber takes a workspace and a number: \(flags.operands.joined(separator: " "))")
        }
        let operand = flags.operands[1]
        guard let number = wholeNumber(operand), AppRule.numbers.contains(number) else {
            return .usage(problem: "renumber needs a number from 1 to 9: \(operand)")
        }
        let request = CommandRequest.renumber(
            workspace: flags.operands[0], number: number, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `delete <workspace> --yes --display <display> --into <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    /// `--yes` is the confirmation, so without it only a dry run goes through.
    /// `--into` names the workspace the windows join, never the deleted one:
    /// the same selector, in any case, is refused here; two selectors that
    /// name one workspace only the app can tell apart.
    private static func parseDelete(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(
            arguments, command: "delete", valueFlags: ["--display", "--into", "--if-rev"], acceptsYes: true)
        {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "delete needs a workspace")
        case 1: break
        default: return .usage(problem: "delete takes one workspace: \(flags.operands.joined(separator: " "))")
        }
        guard flags.isConfirmed || flags.isDryRun else { return .usage(problem: "delete needs --yes") }
        guard let display = flags.values["--display"] else { return .usage(problem: "delete needs --display") }
        guard let into = flags.values["--into"] else { return .usage(problem: "delete needs --into <workspace>") }
        let workspace = flags.operands[0]
        guard into.lowercased() != workspace.lowercased() else {
            return .usage(problem: "delete --into names the workspace being deleted: \(into)")
        }
        let request = CommandRequest.delete(
            workspace: workspace, into: into, display: display, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `show-all [--off] [--dry-run] [--if-rev <revision>] [--json]`.
    private static func parseShowAll(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "show-all", valueFlags: ["--if-rev"], acceptsOff: true) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        guard flags.operands.isEmpty else {
            return .usage(problem: "show-all takes no arguments: \(flags.operands.joined(separator: " "))")
        }
        return .socket(
            .showAll(off: flags.isOff, isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"]), json: flags.json
        )
    }

    /// `new [--name <name>] --display <display> [--dry-run] [--if-rev <revision>] [--json]`.
    /// A name that is blank, digits only or shaped like `id:<n>` once trimmed
    /// is refused here, as for `rename`; any other name is sent as typed, and
    /// the core trims it.
    private static func parseNew(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "new", valueFlags: ["--name", "--display", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        guard flags.operands.isEmpty else {
            return .usage(problem: "new takes no arguments: \(flags.operands.joined(separator: " "))")
        }
        let name = flags.values["--name"]
        if let name, name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .usage(problem: "new needs a name that is not blank")
        }
        if let name, let problem = workspaceNameProblem(name) { return .usage(problem: problem) }
        guard let display = flags.values["--display"] else { return .usage(problem: "new needs --display") }
        let request = CommandRequest.new(
            name: name, display: display, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `template <name> --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    /// After `--`, a name that starts with `-` is a name.
    private static func parseTemplate(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "template") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "template", valueFlags: ["--workspace", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "template needs a name")
        case 1: break
        default: return .usage(problem: "template takes one name: \(flags.operands.joined(separator: " "))")
        }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "template needs --workspace <workspace>")
        }
        let request = CommandRequest.template(
            name: flags.operands[0], workspace: workspace, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `variant <name|n> [--gather] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    /// After `--`, a name that starts with `-` is a name.
    private static func parseVariant(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "variant") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(
            arguments, command: "variant", valueFlags: ["--workspace", "--if-rev"], acceptsGather: true)
        {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "variant needs a name or a number")
        case 1: break
        default: return .usage(problem: "variant takes one name or number: \(flags.operands.joined(separator: " "))")
        }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "variant needs --workspace <workspace>")
        }
        let request = CommandRequest.variant(
            variant: flags.operands[0], workspace: workspace, gathers: flags.isGathering, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `save <name> [--overwrite] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    /// A name that is blank once trimmed is refused here, as for `rename`;
    /// any other name is sent as typed, and the settings trim it. After
    /// `--`, a name that starts with `-` is a name.
    private static func parseSave(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "save") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(
            arguments, command: "save", valueFlags: ["--workspace", "--if-rev"], acceptsOverwrite: true)
        {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "save needs a name")
        case 1: break
        default: return .usage(problem: "save takes one name: \(flags.operands.joined(separator: " "))")
        }
        let name = flags.operands[0]
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .usage(problem: "save needs a name that is not blank")
        }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "save needs --workspace <workspace>")
        }
        let request = CommandRequest.save(
            name: name, overwrite: flags.isOverwrite, workspace: workspace, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `rules`, which takes nothing but `--help`.
    private static func parseRules(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        guard arguments.isEmpty else {
            return .usage(problem: "rules takes no arguments: \(arguments.joined(separator: " "))")
        }
        return .socket(.rules, json: false)
    }

    /// `log [--last <n>] [--category <name>] [--private] [--json]`, the flags
    /// in any order. It reads the file and never asks koko.
    private static func parseLog(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(
            arguments, command: "log", valueFlags: ["--last", "--category"], acceptsPrivate: true)
        {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        guard !flags.isDryRun else { return .usage(problem: "unknown option for log: --dry-run") }
        guard flags.operands.isEmpty else {
            return .usage(problem: "log takes no arguments: \(flags.operands.joined(separator: " "))")
        }
        var last: Int?
        if let text = flags.values["--last"] {
            guard let number = wholeNumber(text) else {
                return .usage(problem: "log --last needs a number of 1 or more: \(text)")
            }
            last = number
        }
        var category: EventLogRecord.Category?
        if let text = flags.values["--category"] {
            guard let named = EventLogRecord.Category(rawValue: text) else {
                return .usage(problem: "log --category needs a category koko writes: \(text)")
            }
            category = named
        }
        return .offline(.log(last: last, category: category, json: flags.json, showsPrivate: flags.showsPrivate))
    }

    /// `rule-set <bundle-id> <workspace> [--switch] [--dry-run] [--if-rev <revision>] [--json]`.
    private static func parseRuleSet(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "rule-set", valueFlags: ["--if-rev"], acceptsSwitch: true) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0, 1: return .usage(problem: "rule-set needs a bundle id and a workspace")
        case 2: break
        default:
            return .usage(
                problem: "rule-set takes a bundle id and a workspace: \(flags.operands.joined(separator: " "))")
        }
        if let problem = bundleIDProblem(flags.operands[0]) { return .usage(problem: problem) }
        let request = CommandRequest.ruleSet(
            app: flags.operands[0], workspace: flags.operands[1], switches: flags.isSwitching,
            isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `rule-remove <bundle-id> [--dry-run] [--if-rev <revision>] [--json]`.
    private static func parseRuleRemove(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "rule-remove", valueFlags: ["--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "rule-remove needs a bundle id")
        case 1: break
        default: return .usage(problem: "rule-remove takes one bundle id: \(flags.operands.joined(separator: " "))")
        }
        if let problem = bundleIDProblem(flags.operands[0]) { return .usage(problem: problem) }
        let request = CommandRequest.ruleRemove(
            app: flags.operands[0], isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `prefer <workspace> <slot> | --clear [--dry-run] [--if-rev <revision>] [--json]`.
    /// Whether the slot exists only the app knows.
    private static func parsePrefer(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "prefer", valueFlags: ["--if-rev"], acceptsClear: true) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch (flags.operands.count, flags.isClearing) {
        case (0, _): return .usage(problem: "prefer needs a workspace")
        case (1, false): return .usage(problem: "prefer needs a slot or --clear")
        case (1, true), (2, false): break
        case (2, true): return .usage(problem: "prefer takes a slot or --clear, not both")
        default:
            return .usage(problem: "prefer takes a workspace and a slot: \(flags.operands.joined(separator: " "))")
        }
        let request = CommandRequest.prefer(
            workspace: flags.operands[0], slot: flags.operands.count == 2 ? flags.operands[1] : nil,
            isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `profile list`, or `profile add|remove|use <name> [--dry-run] [--if-rev <revision>] [--json]`.
    /// Whether the profile exists only the app knows.
    private static func parseProfile(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        let rest = Array(arguments.dropFirst())
        let change: (String) -> ProfileChange
        switch arguments.first {
        case "list":
            guard rest.isEmpty else {
                return .usage(problem: "profile list takes no arguments: \(rest.joined(separator: " "))")
            }
            return .socket(.profiles, json: false)
        case "add": change = { .add(name: $0) }
        case "remove": change = { .remove(name: $0) }
        case "use": change = { .use(name: $0) }
        default: return .usage(problem: "profile needs list, add, remove or use")
        }
        let command = "profile \(arguments[0])"
        let flags: MutationFlags
        switch MutationFlags.read(rest, command: command, valueFlags: ["--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "\(command) needs a profile name")
        case 1: break
        default: return .usage(problem: "\(command) takes one profile name: \(flags.operands.joined(separator: " "))")
        }
        guard !flags.operands[0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .usage(problem: "\(command) needs a profile name that is not blank")
        }
        let request = CommandRequest.profile(
            change(flags.operands[0]), isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `arrangement list`, `arrangement show [<combination>]`, `arrangement save`, or
    /// `arrangement apply|remove [<combination>]`, each but `list` and `show` with
    /// `[--dry-run] [--if-rev <revision>] [--json]`. Whether a combination is
    /// saved only the app knows.
    private static func parseArrangement(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        let rest = Array(arguments.dropFirst())
        let takesCombination: Bool
        switch arguments.first {
        case "list":
            guard rest.isEmpty else {
                return .usage(problem: "arrangement list takes no arguments: \(rest.joined(separator: " "))")
            }
            return .socket(.arrangements, json: false)
        case "show":
            let options = rest.prefix(while: { $0 != "--" })
            if let option = options.first(where: { $0.hasPrefix("-") }) {
                return .usage(problem: "unknown option for arrangement show: \(option)")
            }
            let operands = Array(options) + rest.dropFirst(options.count + 1)
            guard operands.count <= 1 else {
                return .usage(
                    problem: "arrangement show takes at most one combination: \(operands.joined(separator: " "))")
            }
            return .socket(.arrangementShow(combination: operands.first), json: false)
        case "save": takesCombination = false
        case "apply", "remove": takesCombination = true
        default: return .usage(problem: "arrangement needs list, show, save, apply or remove")
        }
        let command = "arrangement \(arguments[0])"
        let flags: MutationFlags
        switch MutationFlags.read(rest, command: command, valueFlags: ["--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        guard flags.operands.count <= (takesCombination ? 1 : 0) else {
            let wanted = takesCombination ? "takes at most one combination" : "takes no combination"
            return .usage(problem: "\(command) \(wanted): \(flags.operands.joined(separator: " "))")
        }
        let combination = flags.operands.first
        let action: ArrangementAction =
            switch arguments[0] {
            case "apply": .apply(combination: combination)
            case "remove": .remove(combination: combination)
            default: .save
            }
        let request = CommandRequest.arrangement(
            action, isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `display-rule list <profile>`, `display-rule add <profile> <slot> --name <text>|--uuid <uuid>`,
    /// `display-rule remove <profile> <slot>`, `display-rule add-uuid <profile> <slot> <uuid>` and
    /// `display-rule rename <profile> <slot> <new slot>`, each but `list` with
    /// `[--dry-run] [--if-rev <revision>] [--json]`. A UUID must read as one
    /// and is sent in capitals, as CoreGraphics gives it; a slot name
    /// `ProfileChange.slotNameProblem` refuses is a usage error: for `rename`
    /// the new one, so that an unknown old slot gets the app's reply.
    private static func parseDisplayRule(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        let rest = Array(arguments.dropFirst())
        let operandCount: Int
        switch arguments.first {
        case "list":
            guard rest.count == 1 else { return .usage(problem: "display-rule list takes one profile name") }
            return .socket(.displayRules(profile: rest[0]), json: false)
        case "add", "remove": operandCount = 2
        case "add-uuid", "rename": operandCount = 3
        default: return .usage(problem: "display-rule needs list, add, remove, add-uuid or rename")
        }
        let command = "display-rule \(arguments[0])"
        let isAdd = arguments[0] == "add"
        let flags: MutationFlags
        switch MutationFlags.read(
            rest, command: command, valueFlags: isAdd ? ["--if-rev", "--name", "--uuid"] : ["--if-rev"])
        {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        guard flags.operands.count == operandCount else {
            let wanted =
                switch arguments[0] {
                case "add-uuid": "a profile, a slot and a UUID"
                case "rename": "a profile, a slot and a new slot name"
                default: "a profile and a slot"
                }
            return .usage(problem: "\(command) takes \(wanted)")
        }
        let (profile, slot) = (flags.operands[0], flags.operands[1])
        let isRename = arguments[0] == "rename"
        if let problem = ProfileChange.slotNameProblem(isRename ? flags.operands[2] : slot) {
            return .usage(problem: problem)
        }
        let change: ProfileChange
        switch arguments[0] {
        case "add":
            switch (flags.values["--name"], flags.values["--uuid"]) {
            case (let text?, nil):
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return .usage(problem: "display-rule add --name needs text that is not blank")
                }
                change = .addRule(profile: profile, rule: SlotRule(slot: slot, nameContains: text))
            case (nil, let text?):
                guard let uuid = UUID(uuidString: text) else { return .usage(problem: "not a UUID: \(text)") }
                change = .addRule(profile: profile, rule: SlotRule(slot: slot, uuids: [uuid.uuidString]))
            default: return .usage(problem: "display-rule add needs --name <text> or --uuid <uuid>, not both")
            }
        case "remove": change = .removeRule(profile: profile, slot: slot)
        case "rename": change = .renameRule(profile: profile, slot: slot, to: flags.operands[2])
        default:
            guard let uuid = UUID(uuidString: flags.operands[2]) else {
                return .usage(problem: "not a UUID: \(flags.operands[2])")
            }
            change = .addUUID(profile: profile, slot: slot, uuid: uuid.uuidString)
        }
        let request = CommandRequest.profile(change, isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `variant-add <name> --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    /// A name that is blank or digits only once trimmed is refused here, as for `rename`;
    /// any other name is sent as typed, and the core trims it. After `--`,
    /// a name that starts with `-` is a name.
    private static func parseVariantAdd(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "variant-add") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "variant-add", valueFlags: ["--workspace", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "variant-add needs a name")
        case 1: break
        default: return .usage(problem: "variant-add takes one name: \(flags.operands.joined(separator: " "))")
        }
        let name = flags.operands[0]
        guard !isBlank(name) else { return .usage(problem: "variant-add needs a name") }
        if let problem = digitsOnlyProblem(name, kind: "variant") { return .usage(problem: problem) }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "variant-add needs --workspace <workspace>")
        }
        let request = CommandRequest.variantAdd(
            name: name, workspace: workspace, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `variant-rename <name|n> <new-name> --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    /// A new name that is blank or digits only once trimmed is refused here; any other is
    /// sent as typed. After `--`, a name that starts with `-` is a name.
    private static func parseVariantRename(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "variant-rename") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "variant-rename", valueFlags: ["--workspace", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "variant-rename needs a name or a number")
        case 1: return .usage(problem: "variant-rename needs a name")
        case 2: break
        default:
            return .usage(
                problem: "variant-rename takes a variant and a name: \(flags.operands.joined(separator: " "))")
        }
        let name = flags.operands[1]
        guard !isBlank(name) else { return .usage(problem: "variant-rename needs a name") }
        if let problem = digitsOnlyProblem(name, kind: "variant") { return .usage(problem: problem) }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "variant-rename needs --workspace <workspace>")
        }
        let request = CommandRequest.variantRename(
            variant: flags.operands[0], name: name, workspace: workspace, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `variant-delete <name|n> --yes --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    /// `--yes` is the confirmation, as for `delete`, so without it only a
    /// dry run goes through. After `--`, a name that starts with `-` is a
    /// name.
    private static func parseVariantDelete(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "variant-delete") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(
            arguments, command: "variant-delete", valueFlags: ["--workspace", "--if-rev"], acceptsYes: true)
        {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "variant-delete needs a name or a number")
        case 1: break
        default:
            return .usage(problem: "variant-delete takes one name or number: \(flags.operands.joined(separator: " "))")
        }
        guard flags.isConfirmed || flags.isDryRun else { return .usage(problem: "variant-delete needs --yes") }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "variant-delete needs --workspace <workspace>")
        }
        let request = CommandRequest.variantDelete(
            variant: flags.operands[0], workspace: workspace, isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `seat <bundle-id> <zone> [--variant <name|n>] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`,
    /// the zone a whole number of 1 or more with no upper cap, as for `zone`.
    private static func parseSeat(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "seat") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "seat", valueFlags: ["--variant", "--workspace", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0, 1: return .usage(problem: "seat needs a bundle id and a zone number")
        case 2: break
        default:
            return .usage(problem: "seat takes a bundle id and a zone number: \(flags.operands.joined(separator: " "))")
        }
        if let problem = bundleIDProblem(flags.operands[0]) { return .usage(problem: problem) }
        guard let zone = wholeNumber(flags.operands[1]) else {
            return .usage(problem: "seat needs a zone number of 1 or more: \(flags.operands[1])")
        }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "seat needs --workspace <workspace>")
        }
        let request = CommandRequest.seat(
            app: flags.operands[0], zone: zone, variant: flags.values["--variant"], workspace: workspace,
            isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// `unseat <bundle-id> [--variant <name|n>] --workspace <workspace> [--dry-run] [--if-rev <revision>] [--json]`.
    private static func parseUnseat(_ arguments: [String]) -> Parsed {
        if arguments.prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) { return .help }
        if let given = displayGiven(arguments, command: "unseat") { return given }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "unseat", valueFlags: ["--variant", "--workspace", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "unseat needs a bundle id")
        case 1: break
        default: return .usage(problem: "unseat takes one bundle id: \(flags.operands.joined(separator: " "))")
        }
        if let problem = bundleIDProblem(flags.operands[0]) { return .usage(problem: problem) }
        guard let workspace = flags.values["--workspace"] else {
            return .usage(problem: "unseat needs --workspace <workspace>")
        }
        let request = CommandRequest.unseat(
            app: flags.operands[0], variant: flags.values["--variant"], workspace: workspace,
            isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    private static func isBlank(_ name: String) -> Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Why `name` cannot be a workspace name, nil when it can: one of ASCII
    /// digits only (`digitsOnlyProblem`) or shaped like the `id:<n>` selector,
    /// which the resolver reads before names, so `delete id:2` would take the
    /// workspace with id 2. Both count once trimmed, as the core trims a name.
    private static func workspaceNameProblem(_ name: String) -> String? {
        if let problem = digitsOnlyProblem(name, kind: "workspace") { return problem }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("id:") else { return nil }
        let digits = trimmed.dropFirst(3)
        guard digits.first != "0", !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }),
            Int(digits) != nil
        else { return nil }
        return "a workspace name cannot be an id: \(trimmed)"
    }

    /// Why `name` cannot be a `kind` name ("workspace" or "variant"), nil
    /// when it can: one of ASCII digits only once trimmed, as the core trims
    /// it. Such a name is shadowed by a number selector (a one-digit
    /// workspace name by the workspace number, any variant name by the
    /// variant number), and `delete` or `variant-delete` would take the
    /// number; all digits are refused for both kinds, so the rule is one.
    private static func digitsOnlyProblem(_ name: String, kind: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return "a \(kind) name cannot be only digits: \(trimmed)"
    }

    /// Why `bundleID` cannot be one, nil when it can: koko cannot tell
    /// whether an app has it, so only an empty one or one with a
    /// whitespace character is refused.
    private static func bundleIDProblem(_ bundleID: String) -> String? {
        bundleID.isEmpty || bundleID.contains(where: \.isWhitespace)
            ? "a bundle id cannot be empty or contain spaces" : nil
    }

    /// The `--window` value, a window key's raw value, or nil for `front`,
    /// the front window of the focused display the hotkeys act on. The flag
    /// is required, and anything but `front` or a whole number of 1 or more
    /// is a usage error.
    private static func windowKey(_ flags: MutationFlags, command: String) -> Result<Int?, MutationFlags.Problem> {
        guard let value = flags.values["--window"] else {
            return .failure(MutationFlags.Problem(text: "\(command) needs --window <key> or --window front"))
        }
        if value == "front" { return .success(nil) }
        guard let key = wholeNumber(value) else {
            return .failure(MutationFlags.Problem(text: "\(command) needs a window key of 1 or more: \(value)"))
        }
        return .success(key)
    }

    /// A whole number of 1 or more in plain ASCII digits, with no sign and
    /// no leading zero, that fits an `Int`.
    private static func wholeNumber(_ text: String) -> Int? {
        guard text.first != "0", text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(text, radix: 10)
    }

    /// The usage error for a `--display` before any `--`, for a command
    /// that acts on a workspace, shown or hidden, named by `--workspace`;
    /// nil without one.
    private static func displayGiven(_ arguments: [String], command: String) -> Parsed? {
        guard arguments.prefix(while: { $0 != "--" }).contains("--display") else { return nil }
        return .usage(problem: "\(command) takes --workspace, not --display")
    }

    /// Help, or the usage error for a `--display` anywhere, for a command
    /// on the front window of the focused display, which never takes one;
    /// nil when neither applies.
    private static func helpOrDisplay(_ arguments: [String], command: String) -> Parsed? {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        guard arguments.contains("--display") else { return nil }
        return .usage(problem: "\(command) acts on the focused display; it takes no --display")
    }

    /// The flags every command that may change the desk takes, `--json`,
    /// `--dry-run` and `--if-rev`, plus the command's own, read in any order.
    private struct MutationFlags {
        struct Problem: Error {
            let text: String
        }

        var json = false
        var isDryRun = false
        /// `--yes`, which only a command that `acceptsYes` reads.
        var isConfirmed = false
        /// `--overwrite`, which only a command that `acceptsOverwrite` reads.
        var isOverwrite = false
        /// `--clear`, which only a command that `acceptsClear` reads.
        var isClearing = false
        /// `--seat`, which only a command that `acceptsSeat` reads.
        var isSeating = false
        /// `--gather`, which only a command that `acceptsGather` reads.
        var isGathering = false
        /// `--off`, which only a command that `acceptsOff` reads.
        var isOff = false
        /// `--switch`, which only a command that `acceptsSwitch` reads.
        var isSwitching = false
        /// `--private`, which only a command that `acceptsPrivate` reads.
        var showsPrivate = false
        /// The value given to each flag that takes one; the last wins.
        var values: [String: String] = [:]
        /// The arguments that are not flags, in order.
        var operands: [String] = []

        /// A flag's value is the next argument; one that starts with `-`
        /// is the next flag, so the value is missing. Every argument after
        /// `--` is an operand.
        static func read(
            _ arguments: [String], command: String, valueFlags: Set<String>, acceptsYes: Bool = false,
            acceptsOverwrite: Bool = false, acceptsClear: Bool = false, acceptsSeat: Bool = false,
            acceptsGather: Bool = false, acceptsOff: Bool = false, acceptsSwitch: Bool = false,
            acceptsPrivate: Bool = false
        ) -> Result<Self, Problem> {
            var flags = MutationFlags()
            var remaining = arguments[...]
            while let argument = remaining.popFirst() {
                switch argument {
                case "--json": flags.json = true
                case "--dry-run": flags.isDryRun = true
                case "--yes" where acceptsYes: flags.isConfirmed = true
                case "--overwrite" where acceptsOverwrite: flags.isOverwrite = true
                case "--clear" where acceptsClear: flags.isClearing = true
                case "--seat" where acceptsSeat: flags.isSeating = true
                case "--gather" where acceptsGather: flags.isGathering = true
                case "--off" where acceptsOff: flags.isOff = true
                case "--switch" where acceptsSwitch: flags.isSwitching = true
                case "--private" where acceptsPrivate: flags.showsPrivate = true
                case "--":
                    flags.operands.append(contentsOf: remaining)
                    return .success(flags)
                case _ where valueFlags.contains(argument):
                    guard let value = remaining.first, !value.hasPrefix("-") else {
                        return .failure(Problem(text: "\(argument) needs a value"))
                    }
                    remaining = remaining.dropFirst()
                    flags.values[argument] = value
                case _ where argument.hasPrefix("-"):
                    return .failure(Problem(text: "unknown option for \(command): \(argument)"))
                default: flags.operands.append(argument)
                }
            }
            return .success(flags)
        }
    }
}
