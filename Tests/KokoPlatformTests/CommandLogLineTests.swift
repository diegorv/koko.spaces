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
