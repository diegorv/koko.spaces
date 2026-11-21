import Foundation
import KokoCore
import Testing

struct SettingsCodecTests {
    private let orange = FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1)

    private func object(_ data: Data) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func data(_ object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    @Test(arguments: [
        UserSettings(),
        UserSettings(focusBorderColor: FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1)),
        UserSettings(
            focusBorderColor: FocusBorderSettings.Color(red: 0, green: 0, blue: 1, alpha: 51 / 255),
            focusBorderWidth: 6.5, barTopInset: 54),
        UserSettings(templates: [
            Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)]),
            Template(name: "Top and bottom", zones: [ZoneRect(0, 0, 1, 1.0 / 3), ZoneRect(0, 1.0 / 3, 1, 2.0 / 3)]),
        ]),
    ])
    func `settings round-trip`(settings: UserSettings) throws {
        #expect(try SettingsCodec.decode(SettingsCodec.encode(settings)) == settings)
    }

    @Test func `the built-in settings are no border, a width of 4 and no inset`() {
        let settings = UserSettings()

        #expect(settings.focusBorderColor == nil)
        #expect(settings.focusBorderWidth == 4)
        #expect(settings.barTopInset == 0)
        #expect(settings.templates == [])
    }

    @Test func `the file holds the schema version and the colour as a hex string, opaque without the alpha pair`()
        throws
    {
        let opaque = try object(SettingsCodec.encode(UserSettings(focusBorderColor: orange, barTopInset: 54)))
        let translucent = try object(
            SettingsCodec.encode(
                UserSettings(
                    focusBorderColor: FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 51 / 255))
            ))

        #expect(opaque["schemaVersion"] as? Int == SettingsCodec.currentSchemaVersion)
        #expect(opaque["focusBorderColor"] as? String == "#FF8000")
        #expect(opaque["focusBorderWidth"] as? Double == 4)
        #expect(opaque["barTopInset"] as? Double == 54)
        #expect(translucent["focusBorderColor"] as? String == "#FF800033")
    }

    @Test func `each template is written as its name and its zones as fractions, in order`() throws {
        let settings = UserSettings(templates: [
            Template(name: "Wide", zones: [ZoneRect(0, 0, 0.75, 1), ZoneRect(0.75, 0, 0.25, 1)]),
            Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)]),
        ])

        let templates = try #require(try object(SettingsCodec.encode(settings))["templates"] as? [[String: Any]])

        #expect(templates.map { $0["name"] as? String } == ["Wide", "Full"])
        let zones = try #require(templates.first?["zones"] as? [[String: Double]])
        #expect(zones == [["x": 0, "y": 0, "w": 0.75, "h": 1], ["x": 0.75, "y": 0, "w": 0.25, "h": 1]])
    }

    @Test func `no colour leaves the key out`() throws {
        #expect(try object(SettingsCodec.encode(UserSettings()))["focusBorderColor"] == nil)
    }

    @Test func `a file with only the schema version decodes to the built-in settings`() throws {
        #expect(try SettingsCodec.decode(Data("{\"schemaVersion\": 1}".utf8)) == UserSettings())
    }

    @Test func `a bad colour is no border and a width that is not positive is 4, as with the defaults keys`() throws {
        let root: [String: Any] = [
            "schemaVersion": 1, "focusBorderColor": "orange", "focusBorderWidth": -2, "barTopInset": 30,
        ]

        #expect(try SettingsCodec.decode(data(root)) == UserSettings(barTopInset: 30))
    }

    @Test(arguments: [0, -1, SettingsCodec.currentSchemaVersion + 1])
    func `a schema version other than the current one, with no migration to it, is undecodable`(version: Int) throws {
        var root = try object(SettingsCodec.encode(UserSettings()))
        root["schemaVersion"] = version

        #expect(throws: SettingsError.unsupportedSchemaVersion(version)) {
            try SettingsCodec.decode(data(root))
        }
    }

    @Test func `content that is not settings is undecodable`() {
        #expect(throws: (any Error).self) { try SettingsCodec.decode(Data("not json".utf8)) }
        #expect(throws: (any Error).self) { try SettingsCodec.decode(Data("{}".utf8)) }
        #expect(throws: (any Error).self) {
            try SettingsCodec.decode(Data("{\"schemaVersion\": 1, \"barTopInset\": \"high\"}".utf8))
        }
    }

    /// Version 1 calls the inset `inset`; version 2 renames it to
    /// `barTopInset`; version 3 doubles it, so it depends on the step before.
    private let migrations: [SettingsCodec.Migration] = [
        { object in
            var object = object
            object["barTopInset"] = object["inset"]
            object["inset"] = nil
            return object
        },
        { object in
            var object = object
            object["barTopInset"] = (object["barTopInset"] as? Double ?? 0) * 2
            return object
        },
    ]

    @Test func `an older file goes through each migration step in order before it is decoded`() throws {
        let root: [String: Any] = ["schemaVersion": 1, "inset": 20.0]

        #expect(try SettingsCodec.decode(data(root), migrations: migrations) == UserSettings(barTopInset: 40))
    }

    @Test func `a file at a later version goes only through the steps after it`() throws {
        let root: [String: Any] = ["schemaVersion": 2, "barTopInset": 20.0]

        #expect(try SettingsCodec.decode(data(root), migrations: migrations) == UserSettings(barTopInset: 40))
    }
}
