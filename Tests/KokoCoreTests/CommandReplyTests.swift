import Foundation
import KokoCore
import Testing

struct CommandReplyTests {
    private func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }

    @Test func `a ping reply encodes as one sorted line`() throws {
        let reply = CommandReply.ping(
            app: "0.4.0 (57)", pid: 68444, isReady: true, trust: .trusted, revision: "68444:13")

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    /// The read model travels as the text `encoded()` gave, so the client
    /// prints the same bytes `koko state` prints from the file.
    @Test func `a state reply carries the read model's text as it is`() throws {
        let model = "{\n  \"schemaVersion\" : 6,\n  \"source\" : \"live\"\n}"
        let reply = CommandReply(app: "0.4.0 (57)", outcome: .state(model))

        let line = try reply.line()

        #expect(!text(line).contains("\n"))
        #expect(text(line).hasPrefix(#"{"app":"0.4.0 (57)","ok":true,"protocol":1,"state":"#))
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test(arguments: [(CommandErrorCode.shuttingDown, "shutting_down"), (.refused, "refused")])
    func `shutting down and refused are exit 4`(code: CommandErrorCode, text: String) {
        #expect(code.rawValue == text)
        #expect(code.exitStatus == 4)
    }

    @Test func `a mutation reply encodes every key, null included, as one sorted line`() throws {
        let reply = CommandReply(
            app: "0.4.0 (57)",
            outcome: .mutation(
                .init(
                    changed: true, revision: "68444:13", isDryRun: false, isFocusOnly: false,
                    display: "37D8832A-2D66-02CA-B9F7-8F30A301B230#0", messages: [], workspace: nil,
                    acted: CommandReply.Acted())))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"acted":{},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"ended":[],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `acted names the workspace, window and variant with sorted keys, a missing number as null`() throws {
        let reply = CommandReply(
            app: "0.4.0 (57)",
            outcome: .mutation(
                .init(
                    changed: true, revision: "68444:13", isDryRun: true, isFocusOnly: false,
                    display: "37D8832A-2D66-02CA-B9F7-8F30A301B230#0", messages: [],
                    workspace: CommandReply.Workspace(id: 10, number: nil, name: "Spare"),
                    acted: CommandReply.Acted(
                        workspace: CommandReply.Workspace(id: 10, number: nil, name: "Spare"),
                        window: CommandReply.Window(key: 57, app: "com.apple.Terminal"),
                        variant: CommandReply.Variant(number: 2, name: "Wide")))))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"acted":{"variant":{"name":"Wide","number":2},"window":{"app":"com.apple.Terminal","key":57},"workspace":{"id":10,"name":"Spare","number":null}},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":true,"ended":[],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":{"id":10,"name":"Spare","number":null}}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `ended lists the modes in the order the reply gives them, not sorted`() throws {
        let reply = CommandReply(
            app: "0.4.0 (57)",
            outcome: .mutation(
                .init(
                    changed: true, revision: "68444:13", isDryRun: false, isFocusOnly: false,
                    display: "37D8832A-2D66-02CA-B9F7-8F30A301B230#0", messages: [], workspace: nil,
                    acted: CommandReply.Acted(), ended: ["showAll", "buildMode", "namePrompt"])))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"acted":{},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"ended":["showAll","buildMode","namePrompt"],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `acted with only a window has only that key`() throws {
        let acted = CommandReply.Acted(window: CommandReply.Window(key: 3, app: "com.apple.Notes"))

        #expect(text(try CommandProtocol.encode(acted)) == #"{"window":{"app":"com.apple.Notes","key":3}}"#)
    }

    @Test func `a templates reply encodes as one sorted line`() throws {
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        let reply = CommandReply(
            app: "0.4.0 (57)", outcome: .templates([CommandReply.TemplateEntry(halves, isBuiltIn: true)]))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","ok":true,"protocol":1,"templates":[{"builtIn":true,"name":"Halves","zones":[{"accordion":null,"height":1,"number":1,"width":0.5,"x":0,"y":0},{"accordion":null,"height":1,"number":2,"width":0.5,"x":0.5,"y":0}]}]}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `a template entry numbers its zones and carries its accordion marks`() throws {
        let template = Template(
            name: "Code stack", zones: [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 1)],
            accordions: [TemplateAccordion(zone: 2, direction: .vertical)])

        let entry = CommandReply.TemplateEntry(template, isBuiltIn: false)

        #expect(entry.name == "Code stack")
        #expect(!entry.isBuiltIn)
        #expect(
            entry.zones == [
                CommandReply.TemplateZone(number: 1, x: 0, y: 0, width: 0.6, height: 1, accordion: nil),
                CommandReply.TemplateZone(number: 2, x: 0.6, y: 0, width: 0.4, height: 1, accordion: .vertical),
            ])
    }

    @Test func `a rules reply encodes as one sorted line`() throws {
        let listing = CommandReply.RulesListing(
            appRules: [AppRule(app: BundleID(rawValue: "com.tinyspeck.slackmacgap"), workspace: 3)],
            preferredDisplays: [4: Fixtures.externalID],
            displays: [
                CommandReply.DisplaySlot(
                    display: Fixtures.externalID.key, slot: "unclassified", uuid: Fixtures.externalID.uuid)
            ])
        let reply = CommandReply(app: "0.4.0 (57)", outcome: .rules(listing))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","ok":true,"protocol":1,"rules":{"appRules":[{"app":"com.tinyspeck.slackmacgap","workspace":3}],"displays":[{"display":"D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0","slot":"unclassified","uuid":"D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"}],"preferredDisplays":[{"display":"D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0","workspace":4}]}}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `a profiles reply encodes as one sorted line, a missing active profile as null`() throws {
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let reply = CommandReply(
            app: "0.4.0 (57)", outcome: .profiles(CommandReply.ProfilesListing(active: nil, profiles: [trabalho])))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","ok":true,"profiles":{"active":null,"profiles":[{"name":"trabalho","rules":[{"nameContains":"DELL","slot":"externo 01","uuids":[]}]}]},"protocol":1}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `the rules listing keeps rule order and sorts preferred displays by number`() {
        let rules = [
            AppRule(app: BundleID(rawValue: "com.spotify.client"), workspace: 5),
            AppRule(app: BundleID(rawValue: "com.apple.Terminal"), workspace: 1),
        ]

        let listing = CommandReply.RulesListing(
            appRules: rules, preferredDisplays: [4: Fixtures.externalID, 2: Fixtures.macBookID])

        #expect(listing.appRules == rules)
        #expect(
            listing.preferredDisplays == [
                CommandReply.PreferredDisplay(display: Fixtures.macBookID.key, workspace: 2),
                CommandReply.PreferredDisplay(display: Fixtures.externalID.key, workspace: 4),
            ])
    }

    @Test func `an Engine's error reply carries the revision`() throws {
        let failure = CommandReply.Failure(
            code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3", "id:9"])
        let reply = CommandReply(app: "0.4.0 (57)", outcome: .failure(failure, revision: "68444:12"))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","error":{"choices":["1","2","3","id:9"],"code":"no_such_workspace","message":"No workspace 7"},"ok":false,"protocol":1,"revision":"68444:12"}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `a revision conflict says what changed, or null when koko cannot tell`() throws {
        let failure = CommandReply.Failure(
            code: .revisionConflict, message: "the desk changed: its revision is now 68444:14", choices: [])
        let named = CommandReply(
            app: "0.4.0 (57)",
            outcome: .failure(
                failure, revision: "68444:14",
                conflict: CommandReply.Conflict(changed: ["displays", "workspace:id:3.windows"])))
        let unknown = CommandReply(
            app: "0.4.0 (57)",
            outcome: .failure(failure, revision: "68444:14", conflict: CommandReply.Conflict(changed: nil)))

        let namedLine = try named.line()
        let unknownLine = try unknown.line()

        #expect(
            text(namedLine)
                == #"{"app":"0.4.0 (57)","conflict":{"changed":["displays","workspace:id:3.windows"]},"error":{"choices":[],"code":"revision_conflict","message":"the desk changed: its revision is now 68444:14"},"ok":false,"protocol":1,"revision":"68444:14"}"#
        )
        #expect(
            text(unknownLine)
                == #"{"app":"0.4.0 (57)","conflict":{"changed":null},"error":{"choices":[],"code":"revision_conflict","message":"the desk changed: its revision is now 68444:14"},"ok":false,"protocol":1,"revision":"68444:14"}"#
        )
        #expect(try CommandReply.decode(line: namedLine) == named)
        #expect(try CommandReply.decode(line: unknownLine) == unknown)
    }

    /// The app and the client ship in one bundle, so a code this client
    /// does not know means they do not speak the same protocol.
    @Test func `an error code the client does not know decodes as a protocol mismatch`() throws {
        let line = Data(
            #"{"app":"0.5.0 (60)","error":{"choices":[],"code":"no_such_planet","message":"No planet"},"ok":false,"protocol":1}"#
                .utf8)

        let reply = try CommandReply.decode(line: line)

        guard case .failure(let failure, _, _) = reply.outcome else {
            Issue.record("not a failure: \(reply.outcome)")
            return
        }
        #expect(failure.code == .protocolMismatch)
        #expect(failure.message == "koko answered with the error code no_such_planet, which this client does not know")
    }

    @Test(arguments: [
        (AccessibilityTrust.trusted, "trusted"), (.untrusted, "untrusted"), (.revoked, "revoked"),
    ])
    func `each trust reading has its own text`(trust: AccessibilityTrust, expected: String) throws {
        let reply = CommandReply.ping(app: "0.4.0 (57)", pid: 1, isReady: false, trust: trust, revision: "1:0")

        let line = try reply.line()

        #expect(text(line).contains(#""trust":"\#(expected)""#))
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `an error reply encodes with its code, message and choices`() throws {
        let reply = CommandReply(
            app: "0.4.0 (57)",
            outcome: .failure(.init(code: .protocolMismatch, message: "No workspace 7", choices: ["1", "id:9"])))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","error":{"choices":["1","id:9"],"code":"protocol_mismatch","message":"No workspace 7"},"ok":false,"protocol":1}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `the server's protocol mismatch reply names both protocols`() throws {
        let reply = CommandReply.protocolMismatch(app: "0.4.0 (57)", requestProtocol: 2)

        #expect(reply.protocolVersion == 1)
        #expect(
            reply.outcome
                == .failure(
                    .init(
                        code: .protocolMismatch, message: "koko speaks protocol 1, and this request used protocol 2",
                        choices: [])))
    }

    @Test func `a reply in another protocol decodes as a protocol mismatch, whatever its other keys`() throws {
        let line = Data(#"{"app":"0.5.0 (60)","protocol":2,"shape":"new"}"#.utf8)

        let reply = try CommandReply.decode(line: line)

        #expect(reply.app == "0.5.0 (60)")
        #expect(reply.protocolVersion == 2)
        #expect(
            reply.outcome
                == .failure(
                    .init(
                        code: .protocolMismatch,
                        message: "koko answered in protocol 2, and this client speaks protocol 1", choices: [])))
    }
}
