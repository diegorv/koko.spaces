import KokoCore
import KokoPlatform
import Testing

private let mailKey = "9C1F04B2#0"

/// A mutation reply with nothing acted on, not changed, at `revision`.
private func mutation(
    revision: String = "812:58", changed: Bool = false, isDryRun: Bool = false, display: String? = nil,
    acted: CommandReply.Acted = CommandReply.Acted(), messages: [String] = [], ended: [String] = []
) -> CommandReply {
    CommandReply(
        app: "1.0",
        outcome: .mutation(
            CommandReply.Mutation(
                changed: changed, revision: revision, isDryRun: isDryRun, isFocusOnly: false, display: display,
                messages: messages, workspace: nil, acted: acted, ended: ended)))
}

struct CommandLogLineTests {
    @Test func `a mutation gives its kind, flags, outcome, revision, display, acted ids and durations`() {
        let acted = CommandReply.Acted(
            workspace: CommandReply.Workspace(id: 7, number: 3, name: "Mail"),
            window: CommandReply.Window(key: 41, app: "Mail"))
        let line = CommandLogLine.handled(
            .send(workspace: "7", window: 41, isDryRun: false, ifRevision: "812:57"),
            reply: mutation(changed: true, display: mailKey, acted: acted),
            waited: .milliseconds(3), took: .milliseconds(38))
        #expect(
            line.publicPart
                == "send window 41 if-rev 812:57 -> ok changed rev 812:58 display 9C1F04B2#0 acted ws 7#3 window 41 ended [] wait 3 ms took 38 ms"
        )
    }

    @Test func `a dry run says dry-run and gives the revision it did not move`() {
        let line = CommandLogLine.handled(
            .moveWorkspace(workspace: "2", display: "Dell", isDryRun: true, ifRevision: nil),
            reply: mutation(changed: true, isDryRun: true, display: mailKey),
            waited: .zero, took: .zero)
        #expect(
            line.publicPart
                == "move-workspace dry-run -> ok changed rev 812:58 display 9C1F04B2#0 ended [] wait 0 ms took 0 ms")
    }

    @Test func `a refusal gives its code and revision, and its message only in the private part`() {
        let refused = CommandReply(
            app: "1.0",
            outcome: .failure(
                CommandReply.Failure(code: .noSuchZone, message: "no zone 4 on this display", choices: ["1", "2"]),
                revision: "812:58"))
        let line = CommandLogLine.handled(
            .zone(number: 4, window: nil, seats: true, isDryRun: false, ifRevision: nil), reply: refused,
            waited: .zero, took: .milliseconds(2))
        #expect(line.publicPart == "zone 4 seat -> no_such_zone rev 812:58 wait 0 ms took 2 ms")
        #expect(line.privatePart == "message no zone 4 on this display choices 1, 2")
    }

    @Test func `a refusal without a revision gives only its code`() {
        let refused = CommandReply(
            app: "1.0",
            outcome: .failure(CommandReply.Failure(code: .notReady, message: "koko has not launched", choices: [])))
        let line = CommandLogLine.handled(
            .focus(window: 5, isDryRun: false, ifRevision: nil), reply: refused, waited: .zero, took: .zero)
        #expect(line.publicPart == "focus window 5 -> not_ready wait 0 ms took 0 ms")
    }

    @Test func `names, selectors and bundle ids go only to the private part`() {
        let ruled = CommandLogLine.handled(
            .ruleSet(app: "com.apple.Mail", workspace: "Mail room", switches: true, isDryRun: false, ifRevision: nil),
            reply: mutation(), waited: .zero, took: .zero)
        #expect(ruled.publicPart == "rule-set switch -> ok rev 812:58 ended [] wait 0 ms took 0 ms")
        #expect(ruled.privatePart == "app com.apple.Mail workspace Mail room")

        let renamed = CommandLogLine.handled(
            .rename(workspace: "Mail", name: "Notes", isDryRun: false, ifRevision: nil), reply: mutation(),
            waited: .zero, took: .zero)
        #expect(renamed.publicPart == "rename -> ok rev 812:58 ended [] wait 0 ms took 0 ms")
        #expect(renamed.privatePart == "workspace Mail name Notes")
    }

    @Test(arguments: LoggedRequest.all)
    func `each command names its kind, numbers and flags in public, and what was typed only in private`(
        _ logged: LoggedRequest
    ) {
        let line = CommandLogLine.handled(logged.request, reply: mutation(), waited: .zero, took: .zero)
        #expect(line.publicPart == "\(logged.head) -> ok rev 812:58 ended [] wait 0 ms took 0 ms")
        #expect(line.privatePart == logged.typed)
    }

    @Test func `a mutation's messages and the names it acted on go only to the private part`() {
        let acted = CommandReply.Acted(
            workspace: CommandReply.Workspace(id: 2, number: 2, name: "Chat"),
            window: CommandReply.Window(key: 9, app: "Slack"))
        let line = CommandLogLine.handled(
            .send(workspace: "2", window: nil, isDryRun: false, ifRevision: nil),
            reply: mutation(changed: true, acted: acted, messages: ["Slack moved to Chat"]), waited: .zero, took: .zero)
        #expect(line.publicPart == "send -> ok changed rev 812:58 acted ws 2#2 window 9 ended [] wait 0 ms took 0 ms")
        #expect(line.privatePart == "workspace 2 message Slack moved to Chat ws name Chat window app Slack")
    }

    @Test func `a read gives its kind, and a ping its revision`() {
        let ping = CommandReply(
            app: "1.0", outcome: .ping(CommandReply.Ping(pid: 412, isReady: true, trust: .trusted, revision: "812:58")))
        let pinged = CommandLogLine.handled(.ping, reply: ping, waited: .zero, took: .zero)
        #expect(pinged.publicPart == "ping -> ok rev 812:58 wait 0 ms took 0 ms")
        #expect(pinged.privatePart == nil)

        let state = CommandReply(app: "1.0", outcome: .state("{}"))
        #expect(
            CommandLogLine.handled(.state, reply: state, waited: .zero, took: .zero).publicPart
                == "state -> ok wait 0 ms took 0 ms")
    }

    @Test func `arrangement show is a read named arrangement-show, its combination only in the private part`() {
        let detail = CommandReply.SavedArrangementDetail(
            combination: "built-in", profile: "home", savedAt: nil, shown: [:], workspaces: [])
        let reply = CommandReply(app: "1.0", outcome: .arrangement(detail))
        let line = CommandLogLine.handled(
            .arrangementShow(combination: "built-in"), reply: reply, waited: .zero, took: .zero)
        #expect(line.publicPart == "arrangement-show -> ok wait 0 ms took 0 ms")
        #expect(line.privatePart == "combination built-in")
        #expect(CommandLogLine.level(for: .arrangementShow(combination: "built-in"), reply: reply) == .debug)
    }

    @Test func `a protocol mismatch gives the version the request used`() {
        #expect(CommandLogLine.protocolMismatch(2) == "? protocol 2 -> protocol_mismatch")
    }

    @Test func `a dropped connection gives why`() {
        #expect(CommandLogLine.dropped(.otherUser(501)) == "? dropped another user, uid 501")
        #expect(CommandLogLine.dropped(.unknownPeer) == "? dropped unknown peer")
        #expect(CommandLogLine.dropped(.timeout) == "? dropped no request before the timeout")
        #expect(CommandLogLine.dropped(.closed) == "? dropped closed before a request")
        #expect(CommandLogLine.dropped(.tooLong) == "? dropped request too long")
        #expect(CommandLogLine.dropped(.badJSON) == "? dropped not request JSON")
    }

    @Test func `a successful read is debug and every other request is kept at notice`() {
        let ping = CommandReply(
            app: "1.0", outcome: .ping(CommandReply.Ping(pid: 412, isReady: true, trust: .trusted, revision: "812:58")))
        #expect(CommandLogLine.level(for: .ping, reply: ping) == .debug)
        #expect(
            CommandLogLine.level(for: .templates, reply: CommandReply(app: "1.0", outcome: .templates([]))) == .debug)
        #expect(
            CommandLogLine.level(
                for: .rules,
                reply: CommandReply(
                    app: "1.0", outcome: .rules(CommandReply.RulesListing(appRules: [], preferredDisplays: [:]))))
                == .debug)
        #expect(
            CommandLogLine.level(
                for: .switch(workspace: "2", display: nil, isDryRun: false, ifRevision: nil), reply: mutation())
                == .default)
        let refused = CommandReply(
            app: "1.0", outcome: .failure(CommandReply.Failure(code: .notReady, message: "", choices: [])))
        #expect(CommandLogLine.level(for: .ping, reply: refused) == .default)
    }
}

extension CommandLogLineTests {
    /// A request and the two parts of its line after a plain mutation reply:
    /// `head` is the public part before `->`, `typed` the private part.
    struct LoggedRequest: Sendable, CustomTestStringConvertible {
        let request: CommandRequest
        let head: String
        let typed: String?

        var testDescription: String { head }

        private static let uuid = "37D8832A-2D66-02CA-B9F7-8F30A301B230"

        /// Requests and the lines they log, with their words and flags on and off.
        static let all: [LoggedRequest] = [
            LoggedRequest(
                request: .swap(workspace: "Mail", display: "Dell", isDryRun: false, ifRevision: nil), head: "swap",
                typed: "workspace Mail display Dell"),
            LoggedRequest(
                request: .focusDisplay(display: "Dell", isDryRun: true, ifRevision: nil), head: "focus-display dry-run",
                typed: "display Dell"),
            LoggedRequest(
                request: .renumber(workspace: "Mail", number: 4, isDryRun: false, ifRevision: "812:57"),
                head: "renumber to 4 if-rev 812:57", typed: "workspace Mail"),
            LoggedRequest(
                request: .delete(workspace: "Mail", into: "Chat", display: "Dell", isDryRun: false, ifRevision: nil),
                head: "delete", typed: "workspace Mail into Chat display Dell"),
            LoggedRequest(
                request: .delete(workspace: "Mail", into: "Chat", display: nil, isDryRun: false, ifRevision: nil),
                head: "delete", typed: "workspace Mail into Chat"),
            LoggedRequest(
                request: .showAll(off: true, isDryRun: false, ifRevision: nil), head: "show-all off", typed: nil),
            LoggedRequest(request: .showAll(isDryRun: false, ifRevision: nil), head: "show-all", typed: nil),
            LoggedRequest(
                request: .new(name: "Notes", display: "Dell", isDryRun: false, ifRevision: nil), head: "new",
                typed: "name Notes display Dell"),
            LoggedRequest(
                request: .new(name: nil, display: nil, isDryRun: false, ifRevision: nil), head: "new", typed: nil),
            LoggedRequest(
                request: .template(name: "Review", workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "template",
                typed: "name Review workspace Mail"),
            LoggedRequest(
                request: .variant(variant: "wide", workspace: "Mail", gathers: true, isDryRun: false, ifRevision: nil),
                head: "variant gather", typed: "variant wide workspace Mail"),
            LoggedRequest(
                request: .variant(variant: "wide", workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "variant",
                typed: "variant wide workspace Mail"),
            LoggedRequest(
                request: .save(name: "Review", overwrite: true, workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "save overwrite", typed: "name Review workspace Mail"),
            LoggedRequest(
                request: .save(name: "Review", overwrite: false, workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "save", typed: "name Review workspace Mail"),
            LoggedRequest(
                request: .ruleRemove(app: "com.apple.Mail", isDryRun: false, ifRevision: nil), head: "rule-remove",
                typed: "app com.apple.Mail"),
            LoggedRequest(
                request: .prefer(workspace: "Mail", slot: "desk", isDryRun: false, ifRevision: nil), head: "prefer",
                typed: "workspace Mail slot desk"),
            LoggedRequest(
                request: .prefer(workspace: "Mail", slot: nil, isDryRun: false, ifRevision: nil), head: "prefer",
                typed: "workspace Mail"),
            LoggedRequest(
                request: .variantAdd(name: "wide", workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "variant-add",
                typed: "name wide workspace Mail"),
            LoggedRequest(
                request: .variantRename(
                    variant: "wide", name: "tall", workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "variant-rename", typed: "variant wide name tall workspace Mail"),
            LoggedRequest(
                request: .variantDelete(variant: "wide", workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "variant-delete", typed: "variant wide workspace Mail"),
            LoggedRequest(
                request: .seat(
                    app: "com.apple.Mail", zone: 2, variant: "wide", workspace: "Mail", isDryRun: false, ifRevision: nil
                ),
                head: "seat zone 2", typed: "app com.apple.Mail variant wide workspace Mail"),
            LoggedRequest(
                request: .unseat(
                    app: "com.apple.Mail", variant: nil, workspace: "Mail", isDryRun: false, ifRevision: nil),
                head: "unseat", typed: "app com.apple.Mail workspace Mail"),
            LoggedRequest(
                request: .profile(.add(name: "home"), isDryRun: false, ifRevision: nil), head: "profile-add",
                typed: "name home"),
            LoggedRequest(
                request: .profile(.remove(name: "home"), isDryRun: false, ifRevision: nil), head: "profile-remove",
                typed: "name home"),
            LoggedRequest(
                request: .profile(.use(name: "home"), isDryRun: false, ifRevision: nil), head: "profile-use",
                typed: "name home"),
            LoggedRequest(
                request: .profile(
                    .addRule(profile: "home", rule: SlotRule(slot: "desk", nameContains: "Dell")), isDryRun: false,
                    ifRevision: nil),
                head: "display-rule-add name", typed: "profile home slot desk name Dell"),
            LoggedRequest(
                request: .profile(
                    .addRule(profile: "home", rule: SlotRule(slot: "desk", uuids: [uuid])), isDryRun: false,
                    ifRevision: nil),
                head: "display-rule-add uuid", typed: "profile home slot desk uuid \(uuid)"),
            LoggedRequest(
                request: .profile(.removeRule(profile: "home", slot: "desk"), isDryRun: false, ifRevision: nil),
                head: "display-rule-remove", typed: "profile home slot desk"),
            LoggedRequest(
                request: .profile(
                    .addUUID(profile: "home", slot: "desk", uuid: uuid), isDryRun: false, ifRevision: nil),
                head: "display-rule-add-uuid", typed: "profile home slot desk uuid \(uuid)"),
            LoggedRequest(
                request: .profile(
                    .renameRule(profile: "home", slot: "desk", to: "left"), isDryRun: false, ifRevision: nil),
                head: "display-rule-rename", typed: "profile home slot desk newSlot left"),
            LoggedRequest(
                request: .arrangement(.save, isDryRun: false, ifRevision: nil), head: "arrangement-save", typed: nil),
            LoggedRequest(
                request: .arrangement(.apply(combination: "built-in"), isDryRun: false, ifRevision: nil),
                head: "arrangement-apply", typed: "combination built-in"),
            LoggedRequest(
                request: .arrangement(.apply(combination: nil), isDryRun: false, ifRevision: nil),
                head: "arrangement-apply",
                typed: nil),
            LoggedRequest(
                request: .arrangement(.remove(combination: "built-in"), isDryRun: false, ifRevision: nil),
                head: "arrangement-remove", typed: "combination built-in"),
        ]
    }
}
