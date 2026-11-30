import Foundation
import KokoCore
import Testing

struct CommandRequestTests {
    @Test func `ping encodes as one sorted line with the protocol`() throws {
        let line = try CommandRequest.ping.line()

        #expect(String(decoding: line, as: UTF8.self) == #"{"command":"ping","protocol":1}"#)
        #expect(CommandRequest.decode(line: line) == .request(.ping))
    }

    @Test func `state encodes as one sorted line with the protocol`() throws {
        let line = try CommandRequest.state.line()

        #expect(String(decoding: line, as: UTF8.self) == #"{"command":"state","protocol":1}"#)
        #expect(CommandRequest.decode(line: line) == .request(.state))
    }

    @Test(arguments: [
        (
            CommandRequest.switch(workspace: "2", display: nil, isDryRun: false, ifRevision: nil),
            #"{"command":"switch","dryRun":false,"protocol":1,"workspace":"2"}"#
        ),
        (
            .switch(workspace: "Mail", display: "main", isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"switch","display":"main","dryRun":true,"ifRevision":"68444:13","protocol":1,"workspace":"Mail"}"#
        ),
    ])
    func `switch encodes its selectors and flags as one sorted line`(request: CommandRequest, expected: String) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test func `swap encodes its selectors and flags as one sorted line with the switch keys`() throws {
        let request = CommandRequest.swap(workspace: "3", display: "2", isDryRun: false, ifRevision: "68444:13")

        let line = try request.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == #"{"command":"swap","display":"2","dryRun":false,"ifRevision":"68444:13","protocol":1,"workspace":"3"}"#
        )
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test func `renumber encodes its workspace, its number and its flags as one sorted line`() throws {
        let request = CommandRequest.renumber(workspace: "id:10", number: 3, isDryRun: true, ifRevision: "68444:13")

        let line = try request.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == #"{"command":"renumber","dryRun":true,"ifRevision":"68444:13","number":3,"protocol":1,"workspace":"id:10"}"#
        )
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test func `move-workspace encodes its selectors and flags as one sorted line with the switch keys`() throws {
        let request = CommandRequest.moveWorkspace(workspace: "2", display: "main", isDryRun: true, ifRevision: nil)

        let line = try request.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == #"{"command":"move-workspace","display":"main","dryRun":true,"protocol":1,"workspace":"2"}"#)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (
            CommandRequest.focusDisplay(display: "main", isDryRun: false, ifRevision: nil),
            #"{"command":"focus-display","display":"main","dryRun":false,"protocol":1}"#
        ),
        (
            .focusDisplay(display: "37D8832A-2D66-02CA-B9F7-8F30A301B230#0", isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"focus-display","display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":true,"ifRevision":"68444:13","protocol":1}"#
        ),
    ])
    func `focus-display encodes its display and flags as one sorted line with the switch keys`(
        request: CommandRequest, expected: String
    ) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (
            CommandRequest.send(workspace: "3", isDryRun: false, ifRevision: nil),
            #"{"command":"send","dryRun":false,"protocol":1,"workspace":"3"}"#
        ),
        (
            .zone(number: 2, isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"zone","dryRun":true,"ifRevision":"68444:13","protocol":1,"zone":2}"#
        ),
        (
            .send(workspace: "id:10", window: 7, isDryRun: false, ifRevision: nil),
            #"{"command":"send","dryRun":false,"protocol":1,"window":7,"workspace":"id:10"}"#
        ),
        (
            .zone(number: 1, window: 12, isDryRun: false, ifRevision: nil),
            #"{"command":"zone","dryRun":false,"protocol":1,"window":12,"zone":1}"#
        ),
        (
            .zone(number: 1, window: 12, seats: true, isDryRun: false, ifRevision: nil),
            #"{"command":"zone","dryRun":false,"protocol":1,"seat":true,"window":12,"zone":1}"#
        ),
        (
            .focus(window: 12, isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"focus","dryRun":true,"ifRevision":"68444:13","protocol":1,"window":12}"#
        ),
    ])
    func `send, zone and focus encode their argument and flags as one sorted line`(
        request: CommandRequest, expected: String
    ) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (
            CommandRequest.rename(workspace: "2", name: " Deep work ", isDryRun: false, ifRevision: nil),
            #"{"command":"rename","dryRun":false,"name":" Deep work ","protocol":1,"workspace":"2"}"#
        ),
        (
            .delete(workspace: "3", into: "1", display: "main", isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"delete","display":"main","dryRun":true,"ifRevision":"68444:13","into":"1","protocol":1,"workspace":"3"}"#
        ),
        (
            .delete(workspace: "id:9", into: "Mail", display: nil, isDryRun: false, ifRevision: nil),
            #"{"command":"delete","dryRun":false,"into":"Mail","protocol":1,"workspace":"id:9"}"#
        ),
        (.showAll(isDryRun: false, ifRevision: nil), #"{"command":"show-all","dryRun":false,"protocol":1}"#),
        (
            .showAll(off: true, isDryRun: false, ifRevision: nil),
            #"{"command":"show-all","dryRun":false,"off":true,"protocol":1}"#
        ),
    ])
    func `rename, delete and show-all encode their arguments and flags as one sorted line`(
        request: CommandRequest, expected: String
    ) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (
            CommandRequest.new(name: " Mail ", display: "main", isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"new","display":"main","dryRun":true,"ifRevision":"68444:13","name":" Mail ","protocol":1}"#
        ),
        (
            .new(name: nil, display: nil, isDryRun: false, ifRevision: nil),
            #"{"command":"new","dryRun":false,"protocol":1}"#
        ),
    ])
    func `new encodes its name, display and flags as one sorted line`(request: CommandRequest, expected: String) throws
    {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (CommandRequest.templates, #"{"command":"templates","protocol":1}"#),
        (
            .template(name: "Thirds", workspace: "Mail", isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"template","dryRun":true,"ifRevision":"68444:13","name":"Thirds","protocol":1,"workspace":"Mail"}"#
        ),
        (
            .variant(variant: "2", workspace: "3", isDryRun: false, ifRevision: nil),
            #"{"command":"variant","dryRun":false,"protocol":1,"variant":"2","workspace":"3"}"#
        ),
        (
            .variant(variant: "2", workspace: "id:9", gathers: true, isDryRun: false, ifRevision: nil),
            #"{"command":"variant","dryRun":false,"gather":true,"protocol":1,"variant":"2","workspace":"id:9"}"#
        ),
        (
            .save(name: "Reading", overwrite: true, workspace: "2", isDryRun: false, ifRevision: nil),
            #"{"command":"save","dryRun":false,"name":"Reading","overwrite":true,"protocol":1,"workspace":"2"}"#
        ),
    ])
    func `templates, template, variant and save encode as one sorted line`(
        request: CommandRequest, expected: String
    ) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (CommandRequest.rules, #"{"command":"rules","protocol":1}"#),
        (
            .ruleSet(app: "com.tinyspeck.slackmacgap", workspace: "3", isDryRun: false, ifRevision: "68444:13"),
            #"{"bundleId":"com.tinyspeck.slackmacgap","command":"rule-set","dryRun":false,"ifRevision":"68444:13","protocol":1,"workspace":"3"}"#
        ),
        (
            .ruleSet(app: "com.google.Chrome", workspace: "2", switches: true, isDryRun: false, ifRevision: nil),
            #"{"bundleId":"com.google.Chrome","command":"rule-set","dryRun":false,"protocol":1,"switch":true,"workspace":"2"}"#
        ),
        (
            .ruleRemove(app: "com.google.Chrome", isDryRun: true, ifRevision: nil),
            #"{"bundleId":"com.google.Chrome","command":"rule-remove","dryRun":true,"protocol":1}"#
        ),
        (
            .prefer(workspace: "4", slot: "externo 01", isDryRun: false, ifRevision: nil),
            #"{"command":"prefer","dryRun":false,"protocol":1,"slot":"externo 01","workspace":"4"}"#
        ),
        (
            .prefer(workspace: "4", slot: nil, isDryRun: false, ifRevision: nil),
            #"{"command":"prefer","dryRun":false,"protocol":1,"workspace":"4"}"#
        ),
    ])
    func `rules, rule-set, rule-remove and prefer encode as one sorted line`(
        request: CommandRequest, expected: String
    ) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (
            CommandRequest.variantAdd(name: " wide ", workspace: "Mail", isDryRun: false, ifRevision: nil),
            #"{"command":"variant-add","dryRun":false,"name":" wide ","protocol":1,"workspace":"Mail"}"#
        ),
        (
            .variantRename(variant: "2", name: "tall", workspace: "3", isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"variant-rename","dryRun":true,"ifRevision":"68444:13","name":"tall","protocol":1,"variant":"2","workspace":"3"}"#
        ),
        (
            .variantDelete(variant: "stacked", workspace: "2", isDryRun: false, ifRevision: nil),
            #"{"command":"variant-delete","dryRun":false,"protocol":1,"variant":"stacked","workspace":"2"}"#
        ),
    ])
    func `variant-add, variant-rename and variant-delete encode as one sorted line`(
        request: CommandRequest, expected: String
    ) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        (
            CommandRequest.seat(
                app: "com.tinyspeck.slackmacgap", zone: 2, variant: "Comms", workspace: "Mail", isDryRun: false,
                ifRevision: nil),
            #"{"bundleId":"com.tinyspeck.slackmacgap","command":"seat","dryRun":false,"protocol":1,"variant":"Comms","workspace":"Mail","zone":2}"#
        ),
        (
            .seat(app: "com.a", zone: 1, variant: nil, workspace: "3", isDryRun: true, ifRevision: "68444:13"),
            #"{"bundleId":"com.a","command":"seat","dryRun":true,"ifRevision":"68444:13","protocol":1,"workspace":"3","zone":1}"#
        ),
        (
            .unseat(app: "com.a", variant: "2", workspace: "id:9", isDryRun: false, ifRevision: nil),
            #"{"bundleId":"com.a","command":"unseat","dryRun":false,"protocol":1,"variant":"2","workspace":"id:9"}"#
        ),
    ])
    func `seat and unseat encode as one sorted line`(request: CommandRequest, expected: String) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }

    @Test(arguments: [
        #"{"command":"template","dryRun":false,"name":"Thirds","protocol":1}"#,
        #"{"command":"variant","display":"main","dryRun":false,"protocol":1,"variant":"2"}"#,
        #"{"command":"save","dryRun":false,"name":"Reading","overwrite":false,"protocol":1}"#,
        #"{"command":"variant-add","dryRun":false,"name":"wide","protocol":1}"#,
        #"{"command":"variant-rename","dryRun":false,"name":"tall","protocol":1,"variant":"2"}"#,
        #"{"command":"variant-delete","dryRun":false,"protocol":1,"variant":"2"}"#,
        #"{"bundleId":"com.a","command":"seat","dryRun":false,"protocol":1,"zone":1}"#,
        #"{"bundleId":"com.a","command":"unseat","dryRun":false,"protocol":1}"#,
    ])
    func `a workspace-scoped request without a workspace does not decode`(line: String) {
        #expect(CommandRequest.decode(line: Data(line.utf8)) == .invalid)
    }

    @Test(arguments: [
        (#"{"command":"ping","protocol":2}"#, 2),
        (#"{"command":"warp","protocol":7,"extra":[1]}"#, 7),
    ])
    func `another protocol is a mismatch even when the rest does not decode`(line: String, version: Int) {
        #expect(CommandRequest.decode(line: Data(line.utf8)) == .protocolMismatch(version))
    }

    @Test(arguments: [
        "not json", #"{"command":"ping"}"#, #"{"command":"warp","protocol":1}"#, #"{"protocol":"1"}"#, "",
        #"{"command":"switch","dryRun":false,"protocol":1}"#,
    ])
    func `a line that is not request JSON is invalid`(line: String) {
        #expect(CommandRequest.decode(line: Data(line.utf8)) == .invalid)
    }

    @Test(arguments: [
        (CommandRequest.profiles, #"{"command":"profile-list","protocol":1}"#),
        (.displayRules(profile: "trabalho"), #"{"command":"display-rule-list","profile":"trabalho","protocol":1}"#),
        (
            .profile(.add(name: "trabalho"), isDryRun: false, ifRevision: nil),
            #"{"command":"profile-add","dryRun":false,"name":"trabalho","protocol":1}"#
        ),
        (
            .profile(.remove(name: "casa"), isDryRun: true, ifRevision: nil),
            #"{"command":"profile-remove","dryRun":true,"name":"casa","protocol":1}"#
        ),
        (
            .profile(.use(name: "casa"), isDryRun: false, ifRevision: "68444:13"),
            #"{"command":"profile-use","dryRun":false,"ifRevision":"68444:13","name":"casa","protocol":1}"#
        ),
        (
            .profile(
                .addRule(profile: "trabalho", rule: SlotRule(slot: "externo 01", nameContains: "DELL")),
                isDryRun: false, ifRevision: nil),
            #"{"command":"display-rule-add","dryRun":false,"nameContains":"DELL","profile":"trabalho","protocol":1,"slot":"externo 01"}"#
        ),
        (
            .profile(
                .addRule(
                    profile: "trabalho",
                    rule: SlotRule(slot: "externo 02", uuids: ["5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"])),
                isDryRun: false, ifRevision: nil),
            #"{"command":"display-rule-add","dryRun":false,"profile":"trabalho","protocol":1,"slot":"externo 02","uuid":"5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"}"#
        ),
        (
            .profile(.removeRule(profile: "trabalho", slot: "externo 01"), isDryRun: false, ifRevision: nil),
            #"{"command":"display-rule-remove","dryRun":false,"profile":"trabalho","protocol":1,"slot":"externo 01"}"#
        ),
        (
            .profile(
                .addUUID(profile: "trabalho", slot: "externo 01", uuid: "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"),
                isDryRun: false, ifRevision: nil),
            #"{"command":"display-rule-add-uuid","dryRun":false,"profile":"trabalho","protocol":1,"slot":"externo 01","uuid":"5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"}"#
        ),
        (
            .profile(.renameRule(profile: "home", slot: "Alienware", to: "Mesa"), isDryRun: true, ifRevision: "r7"),
            #"{"command":"display-rule-rename","dryRun":true,"ifRevision":"r7","newSlot":"Mesa","profile":"home","protocol":1,"slot":"Alienware"}"#
        ),
    ])
    func `profile and display-rule requests encode as one sorted line`(request: CommandRequest, expected: String)
        throws
    {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }
    @Test(arguments: [
        (CommandRequest.arrangements, #"{"command":"arrangement-list","protocol":1}"#),
        (CommandRequest.arrangementShow(combination: nil), #"{"command":"arrangement-show","protocol":1}"#),
        (
            .arrangementShow(combination: "built-in,externo 01"),
            #"{"combination":"built-in,externo 01","command":"arrangement-show","protocol":1}"#
        ),
        (
            .arrangement(.save, isDryRun: false, ifRevision: nil),
            #"{"command":"arrangement-save","dryRun":false,"protocol":1}"#
        ),
        (
            .arrangement(.apply(combination: nil), isDryRun: true, ifRevision: "68444:13"),
            #"{"command":"arrangement-apply","dryRun":true,"ifRevision":"68444:13","protocol":1}"#
        ),
        (
            .arrangement(.remove(combination: "built-in,externo 01"), isDryRun: false, ifRevision: nil),
            #"{"combination":"built-in,externo 01","command":"arrangement-remove","dryRun":false,"protocol":1}"#
        ),
    ])
    func `arrangement requests encode as one sorted line`(request: CommandRequest, expected: String) throws {
        let line = try request.line()

        #expect(String(decoding: line, as: UTF8.self) == expected)
        #expect(CommandRequest.decode(line: line) == .request(request))
    }
}
