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
        UserSettings(
            hotkeys: HotkeySettings(
                switchModifiers: [.control, .option], sendModifiers: [.control, .option, .shift],
                zoneModifiers: [.control, .option],
                newWorkspace: KeyCombination("T", modifiers: [.command, .shift]),
                buildMode: KeyCombination("/", modifiers: [.control, .option]),
                showAll: KeyCombination("A", modifiers: [.control, .option]),
                back: KeyCombination("`", modifiers: [.control]),
                cycle: KeyCombination("]", modifiers: [.option, .command]),
                cycleVariant: KeyCombination("V", modifiers: [.control, .option]),
                moveWorkspaceToNextDisplay: KeyCombination("→", modifiers: [.option, .shift]),
                reorderWorkspaceLeft: KeyCombination("[", modifiers: [.control, .command]))),
        UserSettings(variants: [
            3: [
                VariantDefinition(name: "side by side", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]),
                VariantDefinition(name: "free", zones: []),
            ],
            1: [VariantDefinition(name: "Variant 1", zones: [ZoneRect(0, 0, 1, 1)])],
        ]),
        UserSettings(
            accordionPadding: 18,
            templates: [
                Template(
                    name: "Code stack", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
                    accordions: [TemplateAccordion(zone: 2, direction: .vertical)])
            ],
            variants: [
                1: [
                    VariantDefinition(
                        name: "stacked", zones: [ZoneRect(0, 0, 1, 1)],
                        accordions: [TemplateAccordion(zone: 1, direction: .horizontal)])
                ]
            ]),
    ])
    func `settings round-trip`(settings: UserSettings) throws {
        #expect(try SettingsCodec.decode(SettingsCodec.encode(settings)) == settings)
    }

    @Test func `the built-in settings are no border, a width of 3 and no inset`() {
        let settings = UserSettings()

        #expect(settings.focusBorderColor == nil)
        #expect(settings.focusBorderWidth == 3)
        #expect(settings.barTopInset == 0)
        #expect(settings.templates == [])
        #expect(settings.hotkeys == HotkeySettings())
        #expect(settings.variants == [:])
        #expect(settings.accordionPadding == 30)
    }

    @Test func `a template's accordions are written as zone numbers and directions, and none leaves the key out`()
        throws
    {
        let settings = UserSettings(templates: [
            Template(
                name: "Code stack", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
                accordions: [TemplateAccordion(zone: 2, direction: .vertical)]),
            Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)]),
        ])

        let templates = try #require(try object(SettingsCodec.encode(settings))["templates"] as? [[String: Any]])

        let accordions = try #require(templates.first?["accordions"] as? [[String: Any]])
        #expect(accordions.count == 1)
        #expect(accordions.first?["zone"] as? Int == 2)
        #expect(accordions.first?["direction"] as? String == "vertical")
        #expect(templates.last?.keys.sorted() == ["name", "zones"])
    }

    @Test func `a template without accordions decodes with none`() throws {
        let data = Data(
            #"{"schemaVersion": 1, "templates": [{"name": "Full", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}]}]}"#.utf8)

        #expect(try SettingsCodec.decode(data).templates == [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])])
    }

    @Test func `templates with a zone outside the unit square or without a positive size decode as written`() throws {
        let data = Data(
            #"""
            {"schemaVersion": 1, "templates": [
                {"name": "Off screen", "zones": [{"x": 5, "y": 0, "w": 0.5, "h": 1}]},
                {"name": "Flat", "zones": [{"x": 0, "y": 0, "w": 1, "h": 0}]}
            ]}
            """#.utf8)

        let templates = [
            Template(name: "Off screen", zones: [ZoneRect(5, 0, 0.5, 1)]),
            Template(name: "Flat", zones: [ZoneRect(0, 0, 1, 0)]),
        ]
        #expect(try SettingsCodec.decode(data).templates == templates)
        #expect(
            try SettingsCodec.decode(SettingsCodec.encode(UserSettings(templates: templates))).templates == templates)
    }

    @Test(arguments: [
        #"[{"zone": 1, "direction": "diagonal"}, {"zone": 2, "direction": "vertical"}]"#,
        #"[{"zone": 3, "direction": "horizontal"}, {"zone": 2, "direction": "vertical"}]"#,
        #"[{"zone": 0, "direction": "horizontal"}, {"zone": 2, "direction": "vertical"}]"#,
        #"[{"zone": 2, "direction": "vertical"}, {"zone": 2, "direction": "horizontal"}]"#,
        #"[{"zone": "two"}, {"zone": 2, "direction": "vertical"}]"#,
    ])
    func `an accordion entry that does not decode, names no zone or repeats one is dropped, the rest read`(
        accordions: String
    ) throws {
        let data = Data(
            #"""
            {"schemaVersion": 1, "barTopInset": 30, "templates": [{"name": "Code stack", "zones": [{"x": 0, "y": 0, "w": 0.5, "h": 1}, {"x": 0.5, "y": 0, "w": 0.5, "h": 1}], "accordions": \#(accordions)}]}
            """#.utf8)

        let decoded = try SettingsCodec.decode(data)

        #expect(decoded.barTopInset == 30)
        #expect(
            decoded.templates == [
                Template(
                    name: "Code stack", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
                    accordions: [TemplateAccordion(zone: 2, direction: .vertical)])
            ])
    }

    @Test func `accordions that are not a list are none and the template keeps its zones`() throws {
        let data = Data(
            #"""
            {"schemaVersion": 1, "templates": [{"name": "Full", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}], "accordions": "vertical"}]}
            """#.utf8)

        #expect(try SettingsCodec.decode(data).templates == [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])])
    }

    @Test func `a variant definition's accordions round-trip, and one without the key has none`() throws {
        let marked = VariantDefinition(
            name: "stacked", zones: [ZoneRect(0, 0, 1, 1)],
            accordions: [TemplateAccordion(zone: 1, direction: .vertical)])
        let encoded = try object(SettingsCodec.encode(UserSettings(variants: [2: [marked]])))
        let entry = try #require((encoded["variants"] as? [String: [[String: Any]]])?["2"]?.first)
        let plain = Data(
            #"{"schemaVersion": 1, "variants": {"2": [{"name": "stacked", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}]}]}}"#
                .utf8)

        #expect((entry["accordions"] as? [[String: Any]])?.first?["direction"] as? String == "vertical")
        #expect(
            try SettingsCodec.decode(SettingsCodec.encode(UserSettings(variants: [2: [marked]]))).variants == [
                2: [marked]
            ])
        #expect(try SettingsCodec.decode(plain).variants[2]?.first?.accordions == [])
        let unmarked = try object(
            SettingsCodec.encode(
                UserSettings(variants: [2: [VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)])]])))
        #expect((unmarked["variants"] as? [String: [[String: Any]]])?["2"]?.first?.keys.sorted() == ["name", "zones"])
    }

    @Test
    func `a variant definition's seats round-trip as zone numbers and apps in order, and none leaves the key out`()
        throws
    {
        let chrome = BundleID(rawValue: "com.google.Chrome")
        let notes = BundleID(rawValue: "com.apple.Notes")
        let seated = VariantDefinition(
            name: "side by side", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
            seats: [
                VariantSeat(zone: 2, apps: [notes, chrome]),
                VariantSeat(zone: 1, apps: [BundleID(rawValue: "com.microsoft.VSCode")]),
            ])
        let encoded = try object(SettingsCodec.encode(UserSettings(variants: [2: [seated]])))
        let entry = try #require((encoded["variants"] as? [String: [[String: Any]]])?["2"]?.first)
        let seats = try #require(entry["seats"] as? [[String: Any]])
        let plain = Data(
            #"{"schemaVersion": 1, "variants": {"2": [{"name": "stacked", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}]}]}}"#
                .utf8)

        #expect(seats.map { $0["zone"] as? Int } == [2, 1])
        #expect(seats.first?["apps"] as? [String] == ["com.apple.Notes", "com.google.Chrome"])
        #expect(
            try SettingsCodec.decode(SettingsCodec.encode(UserSettings(variants: [2: [seated]]))).variants == [
                2: [seated]
            ])
        #expect(try SettingsCodec.decode(plain).variants[2]?.first?.seats == [])
        let unseated = try object(
            SettingsCodec.encode(
                UserSettings(variants: [2: [VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)])]])))
        #expect((unseated["variants"] as? [String: [[String: Any]]])?["2"]?.first?.keys.sorted() == ["name", "zones"])
    }

    @Test
    func
        `a seat past the variant's zones, one with no apps and an app named twice are dropped, the first naming winning`()
        throws
    {
        let data = Data(
            #"""
            {"schemaVersion": 1, "variants": {"1": [{"name": "side by side", "zones": [{"x": 0, "y": 0, "w": 0.5, "h": 1}, {"x": 0.5, "y": 0, "w": 0.5, "h": 1}], "seats": [{"zone": 3, "apps": ["com.apple.Notes"]}, {"zone": 0, "apps": ["com.apple.Notes"]}, {"zone": 1, "apps": []}, {"zone": 2, "apps": ["com.google.Chrome", "com.google.Chrome"]}, {"zone": 1, "apps": ["com.google.Chrome", "com.apple.Notes"]}, {"zone": "two"}]}]}}
            """#.utf8)

        let seats = try SettingsCodec.decode(data).variants[1]?.first?.seats

        #expect(
            seats == [
                VariantSeat(zone: 2, apps: [BundleID(rawValue: "com.google.Chrome")]),
                VariantSeat(zone: 1, apps: [BundleID(rawValue: "com.apple.Notes")]),
            ])
    }

    @Test(arguments: [
        #""#, #", "accordionPadding": -4"#, #", "accordionPadding": "Infinity""#, #", "accordionPadding": 1e999"#,
    ])
    func `an accordion padding that is missing, negative or not finite reads as 30`(padding: String) throws {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30\#(padding)}"#.utf8)

        let decoded = try SettingsCodec.decode(data)

        #expect(decoded.accordionPadding == 30)
        #expect(decoded.barTopInset == 30)
    }

    private static let chrome = BundleID(rawValue: "com.google.Chrome")
    private static let spotify = BundleID(rawValue: "com.spotify.client")
    private static let external = DisplayID(uuid: "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21", index: 0)

    @Test func `app rules and preferred displays round-trip, and the schema version stays 1`() throws {
        let settings = UserSettings(
            appRules: [AppRule(app: Self.spotify, workspace: 5), AppRule(app: Self.chrome, workspace: 2)],
            profiles: [DisplayProfile(name: "trabalho", preferredDisplays: [4: "externo 01", 2: "built-in"])])

        let encoded = try SettingsCodec.encode(settings)

        #expect(try SettingsCodec.decode(encoded) == settings)
        #expect(try object(encoded)["schemaVersion"] as? Int == 1)
        #expect(SettingsCodec.currentSchemaVersion == 1)
    }

    @Test func `an app rule is written as its app and workspace, a preferred display as its profile's slot by number`()
        throws
    {
        let settings = UserSettings(
            appRules: [AppRule(app: Self.chrome, workspace: 2)],
            profiles: [DisplayProfile(name: "trabalho", preferredDisplays: [4: "externo 01"])])
        let expected = try object(
            Data(
                #"""
                {"appRules": [{"app": "com.google.Chrome", "workspace": 2}], "profiles": [{"name": "trabalho", "rules": [], "preferredDisplays": {"4": "externo 01"}}]}
                """#.utf8))

        let encoded = try object(SettingsCodec.encode(settings))

        #expect(encoded["appRules"] as? NSArray == expected["appRules"] as? NSArray)
        #expect(encoded["profiles"] as? NSArray == expected["profiles"] as? NSArray)
        #expect(encoded["preferredDisplays"] == nil)
    }

    @Test func `a switch rule is written with switch true, and a rule without the key reads false`() throws {
        let settings = UserSettings(
            appRules: [
                AppRule(app: Self.chrome, workspace: 2, switch: true), AppRule(app: Self.spotify, workspace: 5),
            ])
        let expected = try object(
            Data(
                #"""
                {"appRules": [{"app": "com.google.Chrome", "workspace": 2, "switch": true}, {"app": "com.spotify.client", "workspace": 5}]}
                """#.utf8))

        let encoded = try SettingsCodec.encode(settings)

        #expect(try object(encoded)["appRules"] as? NSArray == expected["appRules"] as? NSArray)
        #expect(try SettingsCodec.decode(encoded) == settings)
        let read = try SettingsCodec.decode(
            Data(
                #"{"schemaVersion": 1, "appRules": [{"app": "com.google.Chrome", "workspace": 2, "switch": false}, {"app": "com.spotify.client", "workspace": 5}]}"#
                    .utf8))
        #expect(read.appRules == [AppRule(app: Self.chrome, workspace: 2), AppRule(app: Self.spotify, workspace: 5)])
        #expect(read.appRules.allSatisfy { !$0.switch })
    }

    @Test func `a file without app rules or preferred displays reads none`() throws {
        let settings = try SettingsCodec.decode(Data(#"{"schemaVersion": 1}"#.utf8))

        #expect(settings.appRules == [])
        #expect(settings.profiles == [])
    }

    @Test
    func
        `a rule outside 1 to 9, with no app or for an app ruled already is dropped, the first rule for an app winning`()
        throws
    {
        let data = Data(
            #"""
            {"schemaVersion": 1, "appRules": [{"app": "com.google.Chrome", "workspace": 2}, {"app": "com.spotify.client", "workspace": 0}, {"app": "com.spotify.client", "workspace": 10}, {"app": "", "workspace": 3}, {"app": "com.google.Chrome", "workspace": 4}, {"app": 7, "workspace": 1}, {"app": "com.spotify.client", "workspace": 5}]}
            """#.utf8)

        #expect(
            try SettingsCodec.decode(data).appRules == [
                AppRule(app: Self.chrome, workspace: 2), AppRule(app: Self.spotify, workspace: 5),
            ])
    }

    @Test func `a profile's preferred display with a number outside 1 to 9 is dropped, the rest read`() throws {
        let data = Data(
            #"""
            {"schemaVersion": 1, "profiles": [{"name": "trabalho", "preferredDisplays": {"4": "externo 01", "0": "built-in", "10": "built-in", "four": "built-in"}}]}
            """#.utf8)

        #expect(try SettingsCodec.decode(data).profiles.map(\.preferredDisplays) == [[4: "externo 01"]])
    }

    @Test func `an older file's preferred displays move into each profile with a UUID rule for the display`() throws {
        let data = Data(
            #"""
            {"schemaVersion": 1, "preferredDisplays": {"4": "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0", "5": "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0", "6": "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#1", "2": "no-index"},
             "profiles": [
               {"name": "trabalho", "rules": [{"slot": "externo 01", "nameContains": "DELL"}, {"slot": "externo 02", "uuids": ["D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"]}]},
               {"name": "casa", "rules": [{"slot": "portátil", "uuids": ["D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"]}], "preferredDisplays": {"4": "built-in"}},
               {"name": "viagem", "rules": [{"slot": "externo 01", "nameContains": "ASUS"}]}
             ]}
            """#.utf8)

        let settings = try SettingsCodec.decode(data)

        // Display 5 is named by no UUID rule, and a name rule cannot match a
        // key: dropped. Casa keeps its own preference for 4.
        #expect(
            settings.profiles.map(\.preferredDisplays) == [
                [4: "externo 02", 6: "externo 02"], [4: "built-in", 6: "portátil"], [:],
            ])
        #expect(try object(SettingsCodec.encode(settings))["preferredDisplays"] == nil)
    }

    @Test(arguments: [
        #""appRules": {"app": "com.google.Chrome", "workspace": 2}"#, #""appRules": "Chrome""#,
        #""preferredDisplays": ["D4E2#0"]"#, #""preferredDisplays": {"4": 3}"#,
    ])
    func `app rules or preferred displays of the wrong type are none, and the rest of the file is read`(entry: String)
        throws
    {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30, \#(entry)}"#.utf8)

        #expect(try SettingsCodec.decode(data) == UserSettings(barTopInset: 30))
    }

    @Test func `profiles are written with their rules in order, and the active profile by name`() throws {
        let trabalho = DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "DELL"),
                SlotRule(slot: "externo 02", uuids: [Self.external.uuid]),
            ])
        let settings = UserSettings(profiles: [trabalho, DisplayProfile(name: "casa")], activeProfile: "trabalho")
        let expected = try object(
            Data(
                #"""
                {"activeProfile": "trabalho", "profiles": [{"name": "trabalho", "rules": [{"slot": "externo 01", "nameContains": "DELL", "uuids": []}, {"slot": "externo 02", "uuids": ["D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"]}], "preferredDisplays": {}}, {"name": "casa", "rules": [], "preferredDisplays": {}}]}
                """#.utf8))

        let encoded = try SettingsCodec.encode(settings)

        #expect(try object(encoded)["profiles"] as? NSArray == expected["profiles"] as? NSArray)
        #expect(try object(encoded)["activeProfile"] as? String == "trabalho")
        #expect(try SettingsCodec.decode(encoded) == settings)
    }

    @Test func `a file without profiles reads none and no active profile`() throws {
        let settings = try SettingsCodec.decode(Data(#"{"schemaVersion": 1}"#.utf8))

        #expect(settings.profiles == [])
        #expect(settings.activeProfile == nil)
    }

    @Test(arguments: [
        #""profiles": {"name": "trabalho"}, "activeProfile": "trabalho""#,
        #""profiles": [{"name": "casa"}], "activeProfile": "trabalho""#,
    ])
    func `profiles of the wrong type are none, and an active profile no profile has is none`(entry: String) throws {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30, \#(entry)}"#.utf8)

        let settings = try SettingsCodec.decode(data)

        #expect(settings.barTopInset == 30)
        #expect(settings.activeProfile == nil)
    }

    @Test(arguments: [
        #""#, #", "waitingPlaceSeconds": -4, "provisionalPlaceSeconds": -4"#,
        #", "waitingPlaceSeconds": "Infinity", "provisionalPlaceSeconds": "Infinity""#,
        #", "waitingPlaceSeconds": 1e999, "provisionalPlaceSeconds": 1e999"#,
        #", "waitingPlaceSeconds": "ten", "provisionalPlaceSeconds": [1]"#,
        #", "waitingPlaceSeconds": 86401, "provisionalPlaceSeconds": 86401"#,
        #", "waitingPlaceSeconds": 1e300, "provisionalPlaceSeconds": 1e300"#,
    ])
    func `waiting place times that are missing, negative, not finite, not a number or above a day read as 600 and 30`(
        times: String
    ) throws {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30\#(times)}"#.utf8)

        let decoded = try SettingsCodec.decode(data)

        #expect(decoded.waitingPlaceSeconds == 600)
        #expect(decoded.provisionalPlaceSeconds == 30)
        #expect(decoded.barTopInset == 30)
        #expect(decoded.waitingPlaceSettings.validity == .seconds(600))
        #expect(decoded.waitingPlaceSettings.provisionalWindow == .seconds(30))
    }

    @Test(arguments: [(0.0, 0.0), (120, 5), (86_400, 86_400)])
    func `valid waiting place times read as given and both keys are written`(
        waiting: Double, provisional: Double
    ) throws {
        let data = Data(
            #"{"schemaVersion": 1, "waitingPlaceSeconds": \#(waiting), "provisionalPlaceSeconds": \#(provisional)}"#
                .utf8)

        let decoded = try SettingsCodec.decode(data)
        let encoded = try object(SettingsCodec.encode(decoded))

        #expect(decoded.waitingPlaceSeconds == waiting)
        #expect(decoded.provisionalPlaceSeconds == provisional)
        #expect(decoded.waitingPlaceSettings.validity == .seconds(waiting))
        #expect(decoded.waitingPlaceSettings.provisionalWindow == .seconds(provisional))
        #expect(encoded["waitingPlaceSeconds"] as? Double == waiting)
        #expect(encoded["provisionalPlaceSeconds"] as? Double == provisional)
    }

    @Test func `settings with the default waiting place times write both keys`() throws {
        let encoded = try object(SettingsCodec.encode(UserSettings()))

        #expect(encoded["waitingPlaceSeconds"] as? Double == 600)
        #expect(encoded["provisionalPlaceSeconds"] as? Double == 30)
    }

    @Test(arguments: [
        #""#, #", "pointerFollowsDisplay": 0"#, #", "pointerFollowsDisplay": 1"#,
        #", "pointerFollowsDisplay": "false""#, #", "pointerFollowsDisplay": null"#,
        #", "pointerFollowsDisplay": [false]"#,
    ])
    func `a pointerFollowsDisplay that is missing or not a Boolean reads as true`(entry: String) throws {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30\#(entry)}"#.utf8)

        let decoded = try SettingsCodec.decode(data)

        #expect(decoded.pointerFollowsDisplay)
        #expect(decoded.barTopInset == 30)
    }

    @Test(arguments: [false, true])
    func `pointerFollowsDisplay reads as given and is always written`(isOn: Bool) throws {
        let data = Data(#"{"schemaVersion": 1, "pointerFollowsDisplay": \#(isOn)}"#.utf8)

        let decoded = try SettingsCodec.decode(data)
        let encoded = String(decoding: try SettingsCodec.encode(decoded), as: UTF8.self)
        let builtIn = String(decoding: try SettingsCodec.encode(UserSettings()), as: UTF8.self)

        #expect(decoded.pointerFollowsDisplay == isOn)
        #expect(encoded.contains(#""pointerFollowsDisplay" : \#(isOn)"#))
        #expect(builtIn.contains(#""pointerFollowsDisplay" : true"#))
    }

    @Test(arguments: [
        #""#, #", "fillFrameTolerance": -4"#, #", "fillFrameTolerance": "Infinity""#,
        #", "fillFrameTolerance": 1e999"#, #", "fillFrameTolerance": "eight""#, #", "fillFrameTolerance": 1001"#,
    ])
    func `a fill frame tolerance that is missing, negative, not finite, not a number or above 1 000 reads as 8`(
        tolerance: String
    ) throws {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30\#(tolerance)}"#.utf8)

        let decoded = try SettingsCodec.decode(data)

        #expect(decoded.fillFrameTolerance == 8)
        #expect(decoded.barTopInset == 30)
        #expect(decoded.waitingPlaceSettings.frameTolerance == 8)
    }

    @Test(arguments: [0.0, 20, 1_000])
    func `a valid fill frame tolerance reads as given and the key is written`(tolerance: Double) throws {
        let data = Data(#"{"schemaVersion": 1, "fillFrameTolerance": \#(tolerance)}"#.utf8)

        let decoded = try SettingsCodec.decode(data)
        let encoded = try object(SettingsCodec.encode(decoded))

        #expect(decoded.fillFrameTolerance == tolerance)
        #expect(decoded.waitingPlaceSettings.frameTolerance == tolerance)
        #expect(encoded["fillFrameTolerance"] as? Double == tolerance)
        #expect(try object(SettingsCodec.encode(UserSettings()))["fillFrameTolerance"] as? Double == 8)
    }

    @Test(arguments: [
        #""#, #", "restoreBurstSeconds": -4, "restoreBurstGapSeconds": -4"#,
        #", "restoreBurstSeconds": "Infinity", "restoreBurstGapSeconds": "Infinity""#,
        #", "restoreBurstSeconds": 1e999, "restoreBurstGapSeconds": 1e999"#,
        #", "restoreBurstSeconds": "sixty", "restoreBurstGapSeconds": [1]"#,
        #", "restoreBurstSeconds": 86401, "restoreBurstGapSeconds": 86401"#,
    ])
    func `restore burst times that are missing, negative, not finite, not a number or above a day read as 60 and 10`(
        times: String
    ) throws {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30\#(times)}"#.utf8)

        let decoded = try SettingsCodec.decode(data)

        #expect(decoded.restoreBurstSeconds == 60)
        #expect(decoded.restoreBurstGapSeconds == 10)
        #expect(decoded.barTopInset == 30)
        #expect(decoded.waitingPlaceSettings.burst == .seconds(60))
        #expect(decoded.waitingPlaceSettings.burstGap == .seconds(10))
    }

    @Test func `valid restore burst times read as given and both keys are written`() throws {
        let data = Data(#"{"schemaVersion": 1, "restoreBurstSeconds": 20, "restoreBurstGapSeconds": 3}"#.utf8)

        let decoded = try SettingsCodec.decode(data)
        let encoded = try object(SettingsCodec.encode(decoded))
        let defaults = try object(SettingsCodec.encode(UserSettings()))

        #expect(decoded.restoreBurstSeconds == 20)
        #expect(decoded.restoreBurstGapSeconds == 3)
        #expect(decoded.waitingPlaceSettings.burst == .seconds(20))
        #expect(decoded.waitingPlaceSettings.burstGap == .seconds(3))
        #expect(encoded["restoreBurstSeconds"] as? Double == 20)
        #expect(encoded["restoreBurstGapSeconds"] as? Double == 3)
        #expect(defaults["restoreBurstSeconds"] as? Double == 60)
        #expect(defaults["restoreBurstGapSeconds"] as? Double == 10)
    }

    @Test(arguments: [
        #""#, #", "restoreBurstStartSeconds": -4"#, #", "restoreBurstStartSeconds": "three""#,
        #", "restoreBurstStartSeconds": "Infinity""#, #", "restoreBurstStartSeconds": 1e999"#,
        #", "restoreBurstStartSeconds": 86401"#,
    ])
    func `a restore burst start limit that is missing, negative, not finite, not a number or above a day reads as 180`(
        limit: String
    ) throws {
        let decoded = try SettingsCodec.decode(Data(#"{"schemaVersion": 1\#(limit)}"#.utf8))

        #expect(decoded.restoreBurstStartSeconds == 180)
        #expect(decoded.waitingPlaceSettings.burstStartLimit == .seconds(180))
    }

    @Test func `a valid restore burst start limit reads as given and the key is written`() throws {
        let decoded = try SettingsCodec.decode(Data(#"{"schemaVersion": 1, "restoreBurstStartSeconds": 45}"#.utf8))

        #expect(decoded.waitingPlaceSettings.burstStartLimit == .seconds(45))
        #expect(try object(SettingsCodec.encode(decoded))["restoreBurstStartSeconds"] as? Double == 45)
        #expect(try object(SettingsCodec.encode(UserSettings()))["restoreBurstStartSeconds"] as? Double == 180)
    }

    @Test func `the accordion padding is written and read back, and the schema version stays 1`() throws {
        let encoded = try object(SettingsCodec.encode(UserSettings(accordionPadding: 18)))

        #expect(encoded["accordionPadding"] as? Double == 18)
        #expect(encoded["schemaVersion"] as? Int == 1)
        #expect(SettingsCodec.currentSchemaVersion == 1)
    }

    @Test func `the variants are written by workspace number, each a name and its zones as fractions, in order`()
        throws
    {
        let settings = UserSettings(variants: [
            3: [
                VariantDefinition(name: "side by side", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]),
                VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)]),
            ]
        ])
        let expected = try object(
            Data(
                #"""
                {"variants": {"3": [{"name": "side by side", "zones": [{"x": 0, "y": 0, "w": 0.5, "h": 1}, {"x": 0.5, "y": 0, "w": 0.5, "h": 1}]}, {"name": "stacked", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}]}]}}
                """#.utf8))

        let variants = try #require(try object(SettingsCodec.encode(settings))["variants"] as? NSDictionary)

        #expect(variants == expected["variants"] as? NSDictionary)
    }

    @Test func `a file without variants reads none`() throws {
        #expect(try SettingsCodec.decode(Data(#"{"schemaVersion": 1}"#.utf8)).variants == [:])
    }

    @Test(arguments: [
        #"{"3": "side by side"}"#,
        #"{"three": [{"name": "stacked", "zones": []}]}"#,
        #"{"3": [{"name": "stacked"}]}"#,
        #"[1, 2]"#,
    ])
    func `variants that do not decode are none, the rest of the file read and the error reported`(variants: String)
        throws
    {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30, "variants": \#(variants)}"#.utf8)

        let decoded = try SettingsCodec.decodeReportingHotkeys(data)

        #expect(decoded.settings == UserSettings(barTopInset: 30))
        #expect(decoded.variantsError != nil)
        #expect(decoded.hotkeysError == nil)
    }

    @Test func `variants that decode report no error`() throws {
        let data = try SettingsCodec.encode(
            UserSettings(variants: [2: [VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)])]]))

        #expect(try SettingsCodec.decodeReportingHotkeys(data).variantsError == nil)
        #expect(try SettingsCodec.decodeReportingHotkeys(Data(#"{"schemaVersion": 1}"#.utf8)).variantsError == nil)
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
        #expect(opaque["focusBorderWidth"] as? Double == 3)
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

    @Test func `the hotkeys are written as modifier names for each family and a key with modifiers for each single`()
        throws
    {
        let settings = UserSettings(
            hotkeys: HotkeySettings(
                switchModifiers: [.command, .option], newWorkspace: KeyCombination("T", modifiers: [.shift, .control])))

        let hotkeys = try #require(try object(SettingsCodec.encode(settings))["hotkeys"] as? [String: Any])

        #expect(hotkeys["switchModifiers"] as? [String] == ["option", "command"])
        #expect(hotkeys["sendModifiers"] as? [String] == ["control", "option", "command", "shift"])
        #expect(hotkeys["zoneModifiers"] as? [String] == ["control", "option", "command"])
        let newWorkspace = try #require(hotkeys["newWorkspace"] as? [String: Any])
        #expect(newWorkspace["key"] as? String == "T")
        #expect(newWorkspace["modifiers"] as? [String] == ["control", "shift"])
        let cycle = try #require(hotkeys["cycle"] as? [String: Any])
        #expect(cycle["key"] as? String == "C")
        #expect(cycle["modifiers"] as? [String] == ["control", "option", "command"])
        let cycleVariant = try #require(hotkeys["cycleVariant"] as? [String: Any])
        #expect(cycleVariant["key"] as? String == "L")
        #expect(cycleVariant["modifiers"] as? [String] == ["control", "option", "command"])
        let next = try #require(hotkeys["moveWorkspaceToNextDisplay"] as? [String: Any])
        #expect(next["key"] as? String == "→")
        #expect(next["modifiers"] as? [String] == ["control", "option", "command", "shift"])
        let previous = try #require(hotkeys["moveWorkspaceToPreviousDisplay"] as? [String: Any])
        #expect(previous["key"] as? String == "←")
        #expect(previous["modifiers"] as? [String] == ["control", "option", "command", "shift"])
        let right = try #require(hotkeys["reorderWorkspaceRight"] as? [String: Any])
        #expect(right["key"] as? String == "→")
        #expect(right["modifiers"] as? [String] == ["control", "option", "command"])
        let left = try #require(hotkeys["reorderWorkspaceLeft"] as? [String: Any])
        #expect(left["key"] as? String == "←")
        #expect(left["modifiers"] as? [String] == ["control", "option", "command"])
        #expect(
            Set(hotkeys.keys) == [
                "switchModifiers", "sendModifiers", "zoneModifiers", "newWorkspace", "buildMode", "showAll", "back",
                "cycle", "cycleVariant", "moveWorkspaceToNextDisplay", "moveWorkspaceToPreviousDisplay",
                "reorderWorkspaceRight", "reorderWorkspaceLeft",
            ])
    }

    @Test func `a hotkey missing from the file takes its default and the others are read as written`() throws {
        let root: [String: Any] = [
            "schemaVersion": 1,
            "hotkeys": [
                "sendModifiers": ["shift", "control"], "back": ["key": "Z", "modifiers": ["command", "option"]],
            ],
        ]

        #expect(
            try SettingsCodec.decode(data(root)).hotkeys
                == HotkeySettings(
                    sendModifiers: [.control, .shift], back: KeyCombination("Z", modifiers: [.option, .command])))
        #expect(try SettingsCodec.decode(data(root)).hotkeys.zoneModifiers == [.control, .option, .command])
        #expect(
            try SettingsCodec.decode(data(root)).hotkeys.cycleVariant
                == KeyCombination("L", modifiers: [.control, .option, .command]))
        #expect(
            try SettingsCodec.decode(data(root)).hotkeys.moveWorkspaceToNextDisplay
                == KeyCombination("→", modifiers: [.control, .option, .command, .shift]))
        #expect(
            try SettingsCodec.decode(data(root)).hotkeys.moveWorkspaceToPreviousDisplay
                == KeyCombination("←", modifiers: [.control, .option, .command, .shift]))
    }

    @Test func `a file without the two display moves decodes them to ⌃⌥⌘⇧→ and ⌃⌥⌘⇧←`() throws {
        let root: [String: Any] = [
            "schemaVersion": 1,
            "hotkeys": ["back": ["key": "B", "modifiers": ["control", "option", "command"]]],
        ]

        let hotkeys = try SettingsCodec.decode(data(root)).hotkeys

        #expect(
            hotkeys.moveWorkspaceToNextDisplay == KeyCombination("→", modifiers: [.control, .option, .command, .shift]))
        #expect(
            hotkeys.moveWorkspaceToPreviousDisplay
                == KeyCombination("←", modifiers: [.control, .option, .command, .shift]))
        #expect(hotkeys == HotkeySettings())
    }

    @Test func `a file without the two reorders decodes them to ⌃⌥⌘→ and ⌃⌥⌘←`() throws {
        let root: [String: Any] = [
            "schemaVersion": 1,
            "hotkeys": ["back": ["key": "B", "modifiers": ["control", "option", "command"]]],
        ]

        let hotkeys = try SettingsCodec.decode(data(root)).hotkeys

        #expect(hotkeys.reorderWorkspaceRight == KeyCombination("→", modifiers: [.control, .option, .command]))
        #expect(hotkeys.reorderWorkspaceLeft == KeyCombination("←", modifiers: [.control, .option, .command]))
    }

    @Test func `a letter written in lowercase is read as its key`() throws {
        let root: [String: Any] = ["schemaVersion": 1, "hotkeys": ["back": ["key": "z", "modifiers": ["control"]]]]

        #expect(
            try SettingsCodec.decode(data(root)).hotkeys
                == HotkeySettings(back: KeyCombination("Z", modifiers: [.control])))
    }

    @Test(arguments: [
        #"{"back": {"key": "F1", "modifiers": ["control"]}}"#,
        #"{"back": {"key": "", "modifiers": ["control"]}}"#,
        #"{"back": {"modifiers": ["control"]}}"#,
        #"{"switchModifiers": ["hyper"]}"#,
        #"{"switchModifiers": "control"}"#,
        #"{"newWorkspace": {"key": "N", "modifiers": ["cmd"]}}"#,
        #""hyper""#,
    ])
    func `a hotkey that is not a one-character key with modifier names is the default hotkeys, the rest read`(
        hotkeys: String
    ) throws {
        let data = Data(#"{"schemaVersion": 1, "barTopInset": 30, "hotkeys": \#(hotkeys)}"#.utf8)

        let decoded = try SettingsCodec.decodeReportingHotkeys(data)

        #expect(decoded.settings == UserSettings(barTopInset: 30))
        #expect(decoded.hotkeysError != nil)
        #expect(try SettingsCodec.decode(data) == UserSettings(barTopInset: 30))
    }

    @Test func `hotkeys that decode report no error`() throws {
        let data = try SettingsCodec.encode(UserSettings(hotkeys: HotkeySettings(switchModifiers: [.control])))

        #expect(try SettingsCodec.decodeReportingHotkeys(data).hotkeysError == nil)
        #expect(try SettingsCodec.decodeReportingHotkeys(Data(#"{"schemaVersion": 1}"#.utf8)).hotkeysError == nil)
    }

    @Test func `no colour leaves the key out`() throws {
        #expect(try object(SettingsCodec.encode(UserSettings()))["focusBorderColor"] == nil)
    }

    @Test func `a file with only the schema version decodes to the built-in settings`() throws {
        #expect(try SettingsCodec.decode(Data("{\"schemaVersion\": 1}".utf8)) == UserSettings())
    }

    @Test func `a bad colour is no border and a width that is not positive is 3, as with the defaults keys`() throws {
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
