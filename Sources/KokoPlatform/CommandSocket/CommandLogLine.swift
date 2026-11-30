import Foundation
import KokoCore
import os

/// The text of the `socket` log lines (category `socket`): one line for each
/// request the app answers and one for each connection it drops without a
/// reply. The public part holds the command's wire name, its numbers and
/// flags, the outcome code, the revision, the display key, what the command
/// acted on and the durations. The private part holds what a user typed
/// (selectors, names, bundle ids), the messages, and an error's message and
/// choices (SW-28).
package enum CommandLogLine {
    /// A line's two parts; `privatePart` is nil when the line has none.
    package struct Line: Equatable, Sendable {
        package let publicPart: String
        package let privatePart: String?
    }

    /// Why the server dropped a connection before it had a request.
    package enum DropReason: Error, Equatable, Sendable {
        /// The peer runs as another user.
        case otherUser(uid_t)
        /// `getpeereid` failed, so the peer is not known.
        case unknownPeer
        /// No complete line came before the idle timeout.
        case timeout
        /// The peer closed, or a read failed, before a newline.
        case closed
        /// No newline came within the longest request line.
        case tooLong
        /// The line is not request JSON.
        case badJSON
    }

    /// A request koko answered: what it asked, and what the reply said.
    /// `waited` is the time from the accept to the start of the handling,
    /// `took` the handling itself.
    package static func handled(
        _ request: CommandRequest, reply: CommandReply, waited: Duration, took: Duration
    ) -> Line {
        let shape = parts(of: request)
        let flags = (shape.isDryRun ? ["dry-run"] : []) + pair("if-rev", shape.ifRevision)
        let head = ([shape.name] + shape.words + flags).joined(separator: " ")
        let result = outcome(of: reply).joined(separator: " ")
        let timing = "wait \(milliseconds(waited)) ms took \(milliseconds(took)) ms"
        let typed = shape.hidden + hidden(of: reply)
        return Line(
            publicPart: "\(head) -> \(result) \(timing)",
            privatePart: typed.isEmpty ? nil : typed.joined(separator: " "))
    }

    /// The server answered a request in another protocol `version`.
    package static func protocolMismatch(_ version: Int) -> String {
        "? protocol \(version) -> \(CommandErrorCode.protocolMismatch.rawValue)"
    }

    /// The server dropped a connection for `reason`, with no request to name.
    package static func dropped(_ reason: DropReason) -> String {
        let why =
            switch reason {
            case .otherUser(let uid): "another user, uid \(uid)"
            case .unknownPeer: "unknown peer"
            case .timeout: "no request before the timeout"
            case .closed: "closed before a request"
            case .tooLong: "request too long"
            case .badJSON: "not request JSON"
            }
        return "? dropped \(why)"
    }

    /// The level of a `handled` line: `.debug` for a read that succeeded,
    /// which a client may poll; `.default` (kept) for a mutation, a refusal
    /// or an error.
    package static func level(for request: CommandRequest, reply: CommandReply) -> OSLogType {
        if case .failure = reply.outcome { return .default }
        return isRead(request) ? .debug : .default
    }

    private static func isRead(_ request: CommandRequest) -> Bool {
        switch request {
        case .ping, .state, .templates, .rules, .profiles, .displayRules, .arrangements, .arrangementShow: true
        case .switch, .moveWorkspace, .swap, .send, .zone, .focus, .focusDisplay, .rename, .renumber, .delete,
            .showAll, .new, .template, .variant, .save, .ruleSet, .ruleRemove, .prefer, .variantAdd,
            .variantRename, .variantDelete, .seat, .unseat, .profile, .arrangement:
            false
        }
    }

    /// A request as the log names it. `words` are its numbers and flags, and
    /// `hidden` its selectors, names and bundle ids, as typed.
    private struct Parts {
        let name: String
        var words: [String] = []
        var hidden: [String] = []
        var isDryRun = false
        var ifRevision: String?
    }

    private static func parts(of request: CommandRequest) -> Parts {
        switch request {
        case .ping: Parts(name: "ping")
        case .state: Parts(name: "state")
        case .switch(let workspace, let display, let isDryRun, let ifRevision):
            Parts(
                name: "switch", hidden: pair("workspace", workspace) + pair("display", display),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .moveWorkspace(let workspace, let display, let isDryRun, let ifRevision):
            Parts(
                name: "move-workspace", hidden: pair("workspace", workspace) + pair("display", display),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .swap(let workspace, let display, let isDryRun, let ifRevision):
            Parts(
                name: "swap", hidden: pair("workspace", workspace) + pair("display", display),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .send(let workspace, let window, let isDryRun, let ifRevision):
            Parts(
                name: "send", words: pair("window", window), hidden: pair("workspace", workspace),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .zone(let number, let window, let seats, let isDryRun, let ifRevision):
            Parts(
                name: "zone", words: ["\(number)"] + pair("window", window) + (seats ? ["seat"] : []),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .focus(let window, let isDryRun, let ifRevision):
            Parts(name: "focus", words: pair("window", window), isDryRun: isDryRun, ifRevision: ifRevision)
        case .focusDisplay(let display, let isDryRun, let ifRevision):
            Parts(
                name: "focus-display", hidden: pair("display", display), isDryRun: isDryRun,
                ifRevision: ifRevision)
        case .rename(let workspace, let name, let isDryRun, let ifRevision):
            Parts(
                name: "rename", hidden: pair("workspace", workspace) + pair("name", name), isDryRun: isDryRun,
                ifRevision: ifRevision)
        case .renumber(let workspace, let number, let isDryRun, let ifRevision):
            Parts(
                name: "renumber", words: ["to", "\(number)"], hidden: pair("workspace", workspace),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .delete(let workspace, let into, let display, let isDryRun, let ifRevision):
            Parts(
                name: "delete",
                hidden: pair("workspace", workspace) + pair("into", into) + pair("display", display),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .showAll(let off, let isDryRun, let ifRevision):
            Parts(name: "show-all", words: off ? ["off"] : [], isDryRun: isDryRun, ifRevision: ifRevision)
        case .new(let name, let display, let isDryRun, let ifRevision):
            Parts(
                name: "new", hidden: pair("name", name) + pair("display", display), isDryRun: isDryRun,
                ifRevision: ifRevision)
        case .templates: Parts(name: "templates")
        case .template(let name, let workspace, let isDryRun, let ifRevision):
            Parts(
                name: "template", hidden: pair("name", name) + pair("workspace", workspace), isDryRun: isDryRun,
                ifRevision: ifRevision)
        case .variant(let variant, let workspace, let gathers, let isDryRun, let ifRevision):
            Parts(
                name: "variant", words: gathers ? ["gather"] : [],
                hidden: pair("variant", variant) + pair("workspace", workspace), isDryRun: isDryRun,
                ifRevision: ifRevision)
        case .save(let name, let overwrite, let workspace, let isDryRun, let ifRevision):
            Parts(
                name: "save", words: overwrite ? ["overwrite"] : [],
                hidden: pair("name", name) + pair("workspace", workspace), isDryRun: isDryRun,
                ifRevision: ifRevision)
        case .rules: Parts(name: "rules")
        case .ruleSet(let app, let workspace, let switches, let isDryRun, let ifRevision):
            Parts(
                name: "rule-set", words: switches ? ["switch"] : [],
                hidden: pair("app", app) + pair("workspace", workspace), isDryRun: isDryRun, ifRevision: ifRevision)
        case .ruleRemove(let app, let isDryRun, let ifRevision):
            Parts(name: "rule-remove", hidden: pair("app", app), isDryRun: isDryRun, ifRevision: ifRevision)
        case .prefer(let workspace, let slot, let isDryRun, let ifRevision):
            Parts(
                name: "prefer", hidden: pair("workspace", workspace) + pair("slot", slot),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .variantAdd(let name, let workspace, let isDryRun, let ifRevision):
            Parts(
                name: "variant-add", hidden: pair("name", name) + pair("workspace", workspace),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .variantRename(let variant, let name, let workspace, let isDryRun, let ifRevision):
            Parts(
                name: "variant-rename",
                hidden: pair("variant", variant) + pair("name", name) + pair("workspace", workspace),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .variantDelete(let variant, let workspace, let isDryRun, let ifRevision):
            Parts(
                name: "variant-delete", hidden: pair("variant", variant) + pair("workspace", workspace),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .seat(let app, let zone, let variant, let workspace, let isDryRun, let ifRevision):
            Parts(
                name: "seat", words: ["zone", "\(zone)"],
                hidden: pair("app", app) + pair("variant", variant) + pair("workspace", workspace),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .unseat(let app, let variant, let workspace, let isDryRun, let ifRevision):
            Parts(
                name: "unseat", hidden: pair("app", app) + pair("variant", variant) + pair("workspace", workspace),
                isDryRun: isDryRun, ifRevision: ifRevision)
        case .profiles: Parts(name: "profile-list")
        case .displayRules(let profile): Parts(name: "display-rule-list", hidden: pair("profile", profile))
        case .profile(let change, let isDryRun, let ifRevision):
            switch change {
            case .add(let name):
                Parts(name: "profile-add", hidden: pair("name", name), isDryRun: isDryRun, ifRevision: ifRevision)
            case .remove(let name):
                Parts(name: "profile-remove", hidden: pair("name", name), isDryRun: isDryRun, ifRevision: ifRevision)
            case .use(let name):
                Parts(name: "profile-use", hidden: pair("name", name), isDryRun: isDryRun, ifRevision: ifRevision)
            case .addRule(let profile, let rule):
                Parts(
                    name: "display-rule-add", words: rule.nameContains == nil ? ["uuid"] : ["name"],
                    hidden: pair("profile", profile) + pair("slot", rule.slot) + pair("name", rule.nameContains)
                        + pair("uuid", rule.uuids.first),
                    isDryRun: isDryRun, ifRevision: ifRevision)
            case .removeRule(let profile, let slot):
                Parts(
                    name: "display-rule-remove", hidden: pair("profile", profile) + pair("slot", slot),
                    isDryRun: isDryRun, ifRevision: ifRevision)
            case .addUUID(let profile, let slot, let uuid):
                Parts(
                    name: "display-rule-add-uuid",
                    hidden: pair("profile", profile) + pair("slot", slot) + pair("uuid", uuid), isDryRun: isDryRun,
                    ifRevision: ifRevision)
            case .renameRule(let profile, let slot, let new):
                Parts(
                    name: "display-rule-rename",
                    hidden: pair("profile", profile) + pair("slot", slot) + pair("newSlot", new), isDryRun: isDryRun,
                    ifRevision: ifRevision)
            }
        case .arrangements: Parts(name: "arrangement-list")
        case .arrangementShow(let combination):
            Parts(name: "arrangement-show", hidden: pair("combination", combination))
        case .arrangement(let action, let isDryRun, let ifRevision):
            switch action {
            case .save: Parts(name: "arrangement-save", isDryRun: isDryRun, ifRevision: ifRevision)
            case .apply(let combination):
                Parts(
                    name: "arrangement-apply", hidden: pair("combination", combination), isDryRun: isDryRun,
                    ifRevision: ifRevision)
            case .remove(let combination):
                Parts(
                    name: "arrangement-remove", hidden: pair("combination", combination), isDryRun: isDryRun,
                    ifRevision: ifRevision)
            }
        }
    }

    /// The words after `->`: the outcome code, or `ok` with what the reply
    /// changed, and the revision, when the reply has one.
    private static func outcome(of reply: CommandReply) -> [String] {
        switch reply.outcome {
        case .ping(let ping): ["ok", "rev", ping.revision]
        case .state, .templates, .rules, .profiles, .arrangements, .arrangement: ["ok"]
        case .mutation(let mutation):
            ["ok"] + (mutation.changed ? ["changed"] : []) + ["rev", mutation.revision]
                + pair("display", mutation.display) + acted(mutation.acted)
                + ["ended", "[\(mutation.ended.joined(separator: " "))]"]
        case .failure(let failure, let revision, _): [failure.code.rawValue] + pair("rev", revision)
        }
    }

    /// `acted` with what the command acted on, as ids and numbers; nothing when it acted on none.
    private static func acted(_ acted: CommandReply.Acted) -> [String] {
        var words = pair("ws", acted.workspace.map { "\($0.id)" + ($0.number.map { "#\($0)" } ?? "") })
        words += pair("window", acted.window?.key) + pair("variant", acted.variant?.number)
        return words.isEmpty ? [] : ["acted"] + words
    }

    /// The selectors, names and messages of a reply, as typed or written.
    private static func hidden(of reply: CommandReply) -> [String] {
        switch reply.outcome {
        case .ping, .state, .templates, .rules, .profiles, .arrangements, .arrangement: []
        case .mutation(let mutation):
            (mutation.messages.isEmpty ? [] : ["message", mutation.messages.joined(separator: " / ")])
                + pair("created", mutation.workspace?.name) + pair("ws name", mutation.acted.workspace?.name)
                + pair("window app", mutation.acted.window?.app) + pair("variant name", mutation.acted.variant?.name)
        case .failure(let failure, _, _):
            pair("message", failure.message)
                + (failure.choices.isEmpty ? [] : ["choices", failure.choices.joined(separator: ", ")])
        }
    }

    /// `label value` for a value that is there, nothing for a nil.
    private static func pair(_ label: String, _ value: (some CustomStringConvertible)?) -> [String] {
        value.map { [label, $0.description] } ?? []
    }

    /// Whole milliseconds, rounded down.
    private static func milliseconds(_ duration: Duration) -> Int {
        Int(duration / .milliseconds(1))
    }
}
