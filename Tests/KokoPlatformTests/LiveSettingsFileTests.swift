import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The live file on a real disk, in a temporary folder of its own.
struct LiveSettingsFileTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-settings-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "dev.diegorv.koko-spaces", directoryHint: .isDirectory)

    private var settingsURL: URL { folder.appending(path: "settings.json") }

    private let orange = FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1)

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }

    private func writeFile(_ data: Data) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: settingsURL)
    }

    /// What `load` returned and the day-file records it wrote, read back
    /// from a log in a folder beside the settings folder.
    private func loadLogged() async -> (settings: UserSettings, records: [EventLogRecord]) {
        let logFolder = folder.deletingLastPathComponent().appending(path: "log", directoryHint: .isDirectory)
        let logFile = EventLogFile(folder: logFolder)
        let settings = LiveSettingsFile(folder: folder, eventLog: EventLog(.settings, file: logFile)).load { _ in nil }
        await logFile.finish()
        let records = EventLogRecord.records(in: (try? EventLogFile.read(folder: logFolder)) ?? Data())
        try? FileManager.default.removeItem(at: logFolder)
        return (settings, records)
    }

    @Test func `a launch from the file writes what it held`() async throws {
        defer { removeFolder() }
        try writeFile(
            SettingsCodec.encode(
                UserSettings(
                    templates: [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])],
                    hotkeys: HotkeySettings(switchModifiers: [.control, .option]),
                    variants: [
                        1: [VariantDefinition(name: "Dev", zones: []), VariantDefinition(name: "Talk", zones: [])],
                        2: [VariantDefinition(name: "Mail", zones: [])],
                    ],
                    appRules: [AppRule(app: BundleID(rawValue: "com.apple.Notes"), workspace: 2)],
                    profiles: [DisplayProfile(name: "casa"), DisplayProfile(name: "trabalho")],
                    fillFrameTolerance: 4, restoreBurstSeconds: 90, restoreBurstGapSeconds: 5,
                    restoreBurstStartSeconds: 240)))

        let held = await loadLogged().records
        #expect(
            held.map(\.text) == [
                "settings.json loaded: profiles 2, app rules 1, variant definitions 3, templates 1, hotkeys custom,"
                    + " fillFrameTolerance 4.0, restoreBurstSeconds 90.0, restoreBurstGapSeconds 5.0,"
                    + " restoreBurstStartSeconds 240.0"
            ])
        #expect(held.map(\.category) == [.settings])
        #expect(held.map(\.level) == [.notice])

        try writeFile(SettingsCodec.encode(UserSettings()))
        #expect(
            await loadLogged().records.map(\.text) == [
                "settings.json loaded: profiles 0, app rules 0, variant definitions 0, templates 0, hotkeys default,"
                    + " fillFrameTolerance 8.0, restoreBurstSeconds 60.0, restoreBurstGapSeconds 10.0,"
                    + " restoreBurstStartSeconds 180.0"
            ])
    }

    @Test func `a launch with no file writes that it was created from the defaults`() async {
        defer { removeFolder() }
        let records = await loadLogged().records
        #expect(records.map(\.text) == ["settings.json missing; created from the defaults"])
        #expect(records.map(\.level) == [.notice])
    }

    @Test func `a launch from a corrupt file writes its set-aside line and no loaded line`() async throws {
        defer { removeFolder() }
        try writeFile(Data("not json".utf8))
        let texts = await loadLogged().records.map(\.text)
        #expect(texts.count == 1)
        #expect(texts.first?.hasPrefix("settings unreadable, set aside: ") == true)
    }

    @Test func `the file is settings.json next to state.json`() {
        let file = LiveSettingsFile(bundleID: "dev.diegorv.koko-spaces")

        #expect(file.url == URL.applicationSupportDirectory.appending(path: "dev.diegorv.koko-spaces/settings.json"))
        #expect(file.badURL.lastPathComponent == "settings.json.bad")
    }

    @Test func `with no file the defaults keys are copied into a new file`() throws {
        defer { removeFolder() }
        let defaults: [String: Any] = [
            "focusBorderColor": "#FF8000", "focusBorderWidth": "6", "barTopInset": NSNumber(value: 54),
        ]
        var keysRead: [String] = []

        let settings = LiveSettingsFile(folder: folder).load { key in
            keysRead.append(key)
            return defaults[key]
        }

        let expected = UserSettings(focusBorderColor: orange, focusBorderWidth: 6, barTopInset: 54)
        #expect(settings == expected)
        #expect(Set(keysRead) == ["focusBorderColor", "focusBorderWidth", "barTopInset"])
        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == expected)
    }

    @Test func `with no file and no defaults keys the built-in settings are written with the border on`() throws {
        defer { removeFolder() }

        let settings = LiveSettingsFile(folder: folder).load { _ in nil }

        let expected = UserSettings(focusBorderColor: FocusBorderSettings.defaultColor)
        #expect(settings == expected)
        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == expected)
    }

    @Test func `once the file exists the defaults keys are not read`() throws {
        defer { removeFolder() }
        let saved = UserSettings(focusBorderColor: orange, barTopInset: 30)
        try writeFile(SettingsCodec.encode(saved))
        var keysRead: [String] = []

        let settings = LiveSettingsFile(folder: folder).load { key in
            keysRead.append(key)
            return "#000000"
        }

        #expect(settings == saved)
        #expect(keysRead.isEmpty)
    }

    @Test func `hotkeys written in the file are the ones read at launch`() throws {
        defer { removeFolder() }
        let saved = UserSettings(
            hotkeys: HotkeySettings(
                switchModifiers: [.control, .option], back: KeyCombination("Z", modifiers: [.control, .option])))
        try writeFile(SettingsCodec.encode(saved))

        #expect(LiveSettingsFile(folder: folder).load { _ in nil } == saved)
    }

    @Test func `an invalid set of hotkeys is read as the default hotkeys, and the file keeps it`() throws {
        defer { removeFolder() }
        let written = UserSettings(
            barTopInset: 30,
            hotkeys: HotkeySettings(
                switchModifiers: [.control, .option], sendModifiers: [.control, .option],
                showAll: KeyCombination("A", modifiers: [.option, .command])))
        let data = try SettingsCodec.encode(written)
        try writeFile(data)

        let settings = LiveSettingsFile(folder: folder).load { _ in nil }

        #expect(settings == UserSettings(barTopInset: 30))
        #expect(try Data(contentsOf: settingsURL) == data)
    }

    @Test func `a hand-edited command-only hotkey is read as the default hotkeys, and the rest of the file is kept`()
        throws
    {
        defer { removeFolder() }
        let data = Data(
            #"""
            {"schemaVersion": 1, "focusBorderColor": "#FF8000",
             "templates": [{"name": "Full", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}]}],
             "hotkeys": {"cycle": {"key": "C", "modifiers": ["command"]}}}
            """#.utf8)
        try writeFile(data)

        let settings = LiveSettingsFile(folder: folder).load { _ in nil }

        #expect(
            settings
                == UserSettings(
                    focusBorderColor: orange, templates: [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])]))
        #expect(try SettingsCodec.decodeReportingHotkeys(data).hotkeysError == nil)
        #expect(try Data(contentsOf: settingsURL) == data)
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "settings.json.bad").path))
    }

    @Test func `a hotkey that does not decode is read as the default hotkeys, and the rest of the file is kept`()
        throws
    {
        defer { removeFolder() }
        let data = Data(
            #"""
            {"schemaVersion": 1, "focusBorderColor": "#FF8000",
             "templates": [{"name": "Full", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}]}],
             "hotkeys": {"newWorkspace": {"key": "N", "modifiers": ["cmd"]}}}
            """#.utf8)
        try writeFile(data)

        let settings = LiveSettingsFile(folder: folder).load { _ in nil }

        #expect(
            settings
                == UserSettings(
                    focusBorderColor: orange, templates: [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])]))
        #expect(try Data(contentsOf: settingsURL) == data)
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "settings.json.bad").path))
    }

    @Test func `saving a template over a hotkey that does not decode writes the default hotkeys`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        try writeFile(Data(#"{"schemaVersion": 1, "barTopInset": 30, "hotkeys": {"back": {"key": "F1"}}}"#.utf8))
        var saved = file.load { _ in nil }
        saved.templates = [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])]

        try await file.save(saved, fields: [.templates])

        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == saved)
        #expect(try SettingsCodec.decodeReportingHotkeys(Data(contentsOf: settingsURL)).hotkeysError == nil)
        #expect(saved.hotkeys == HotkeySettings())
    }

    @Test func `saved settings, templates included, are what the next launch reads`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        try writeFile(SettingsCodec.encode(UserSettings(focusBorderColor: orange, barTopInset: 30)))
        var saved = file.load { _ in nil }
        saved.templates = [Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])]

        try await file.save(saved, fields: [.templates])

        #expect(LiveSettingsFile(folder: folder).load { _ in "#000000" } == saved)
    }

    @Test func `a save through a linked settings.json writes the linked file and keeps the link`() async throws {
        defer { removeFolder() }
        let elsewhere = folder.deletingLastPathComponent().appending(path: "dotfiles", directoryHint: .isDirectory)
        let linked = elsewhere.appending(path: "settings.json")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try SettingsCodec.encode(UserSettings(focusBorderColor: orange)).write(to: linked)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: settingsURL, withDestinationURL: linked)
        let file = LiveSettingsFile(folder: folder)
        var saved = file.load { _ in nil }
        saved.templates = [Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])]

        try await file.save(saved, fields: [.templates])

        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: settingsURL.path) == linked.path)
        #expect(try SettingsCodec.decode(Data(contentsOf: linked)) == saved)
    }

    @Test func `a hand edit made after launch survives saving a template`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        let atLaunch = file.load { _ in nil }
        try writeFile(SettingsCodec.encode(UserSettings(focusBorderColor: orange, barTopInset: 30)))
        let wide = Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])
        var withTemplate = atLaunch
        withTemplate.templates = [wide]

        try await file.save(withTemplate, fields: [.templates])

        let expected = UserSettings(focusBorderColor: orange, barTopInset: 30, templates: [wide])
        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == expected)
    }

    @Test func `a hand edit to another field made after launch survives a variants write`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        let atLaunch = file.load { _ in nil }
        try writeFile(SettingsCodec.encode(UserSettings(focusBorderColor: orange, barTopInset: 30)))
        let variants = [3: [VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)])]]
        var withVariants = atLaunch
        withVariants.variants = variants

        try await file.save(withVariants, fields: [.variants])

        let expected = UserSettings(focusBorderColor: orange, barTopInset: 30, variants: variants)
        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == expected)
    }

    @Test func `a hand-edited template with a zone off the unit square survives an unrelated save`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        try writeFile(
            Data(
                #"""
                {"schemaVersion": 1, "focusBorderColor": "#FF8000",
                 "templates": [{"name": "Off screen", "zones": [{"x": 5, "y": 0, "w": 0.5, "h": 1}]}]}
                """#.utf8))
        var atLaunch = file.load { _ in nil }
        atLaunch.focusBorderWidth = 5

        try await file.save(atLaunch, fields: [.focusBorderWidth])

        let written = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: settingsURL)) as? [String: Any])
        let templates = try #require(written["templates"] as? [[String: Any]])
        #expect(templates.count == 1)
        #expect(templates.first?["name"] as? String == "Off screen")
        let zones = try #require(templates.first?["zones"] as? [[String: Any]])
        #expect(zones.count == 1)
        #expect(zones.first?["x"] as? Double == 5)
        #expect(zones.first?["y"] as? Double == 0)
        #expect(zones.first?["w"] as? Double == 0.5)
        #expect(zones.first?["h"] as? Double == 1)
        #expect(
            try SettingsCodec.decode(Data(contentsOf: settingsURL)).templates
                == [Template(name: "Off screen", zones: [ZoneRect(5, 0, 0.5, 1)])])
    }

    @Test func `a hand edit to the app rules made after launch survives a template save`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        let atLaunch = file.load { _ in nil }
        let rules = [AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 2)]
        try writeFile(SettingsCodec.encode(UserSettings(appRules: rules)))
        let wide = Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])
        var withTemplate = atLaunch
        withTemplate.templates = [wide]

        try await file.save(withTemplate, fields: [.templates])

        #expect(
            try SettingsCodec.decode(Data(contentsOf: settingsURL)) == UserSettings(templates: [wide], appRules: rules))
    }

    @Test func `setting a rule or a preferred display keeps a hand edit to the other entries`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        let atLaunch = file.load { _ in nil }
        let handRules = [AppRule(app: BundleID(rawValue: "com.spotify.client"), workspace: 5)]
        let handProfiles = [DisplayProfile(name: "trabalho", preferredDisplays: [3: "built-in"])]
        try writeFile(
            SettingsCodec.encode(UserSettings(barTopInset: 30, appRules: handRules, profiles: handProfiles)))
        let rules = [AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 2)]
        let profiles = [DisplayProfile(name: "trabalho", preferredDisplays: [4: "externo 01"])]
        var withRule = atLaunch
        withRule.appRules = rules
        withRule.profiles = profiles

        try await file.save(withRule, fields: [.appRules])
        #expect(
            try SettingsCodec.decode(Data(contentsOf: settingsURL))
                == UserSettings(barTopInset: 30, appRules: rules, profiles: handProfiles))

        try await file.save(withRule, fields: [.profiles])
        #expect(
            try SettingsCodec.decode(Data(contentsOf: settingsURL))
                == UserSettings(barTopInset: 30, appRules: rules, profiles: profiles))
    }

    @Test func `the first save after an older file moves its preferred displays into the profiles for good`()
        async throws
    {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        try writeFile(
            Data(
                #"""
                {"schemaVersion": 1, "preferredDisplays": {"4": "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0"},
                 "profiles": [{"name": "trabalho", "rules": [{"slot": "externo 01", "uuids": ["D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"]}]}]}
                """#.utf8))
        var settings = file.load { _ in nil }
        #expect(settings.profiles.map(\.preferredDisplays) == [[4: "externo 01"]])

        // Clearing the migrated preference sticks: the file no longer holds the old key to migrate again.
        settings.profiles[0].preferredDisplays = [:]
        try await file.save(settings, fields: [.profiles])

        let written = try JSONSerialization.jsonObject(with: Data(contentsOf: settingsURL)) as? [String: Any]
        #expect(written?["preferredDisplays"] == nil)
        #expect(file.load { _ in nil }.profiles.map(\.preferredDisplays) == [[:]])
    }

    private static let blue = FocusBorderSettings.Color(red: 0, green: 0, blue: 1, alpha: 1)
    private static let full = Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])
    private static let wide = Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])
    private static let handEditedHotkeys = HotkeySettings(switchModifiers: [.control, .option])
    private static let kokoHotkeys = HotkeySettings(sendModifiers: [.option, .shift])
    /// The file as edited by hand after launch: every field differs from koko's.
    private static let handEdited = UserSettings(
        focusBorderColor: blue, focusBorderWidth: 8, barTopInset: 40, templates: [wide], hotkeys: handEditedHotkeys)
    /// koko's settings after the change: no colour, so the border is off.
    private static let koko = UserSettings(
        focusBorderWidth: 2.5, barTopInset: 54, templates: [full], hotkeys: kokoHotkeys)

    /// Each save's fields, and the file after it.
    private static let saves: [(Set<SettingsField>, UserSettings)] = [
        (
            [.focusBorderColor],
            UserSettings(focusBorderWidth: 8, barTopInset: 40, templates: [wide], hotkeys: handEditedHotkeys)
        ),
        (
            [.focusBorderWidth],
            UserSettings(
                focusBorderColor: blue, focusBorderWidth: 2.5, barTopInset: 40, templates: [wide],
                hotkeys: handEditedHotkeys)
        ),
        (
            [.barTopInset],
            UserSettings(
                focusBorderColor: blue, focusBorderWidth: 8, barTopInset: 54, templates: [wide],
                hotkeys: handEditedHotkeys)
        ),
        (
            [.hotkeys],
            UserSettings(
                focusBorderColor: blue, focusBorderWidth: 8, barTopInset: 40, templates: [wide], hotkeys: kokoHotkeys)
        ),
        (
            [.templates],
            UserSettings(
                focusBorderColor: blue, focusBorderWidth: 8, barTopInset: 40, templates: [full],
                hotkeys: handEditedHotkeys)
        ),
        (
            [.focusBorderColor, .focusBorderWidth, .barTopInset, .hotkeys],
            UserSettings(focusBorderWidth: 2.5, barTopInset: 54, templates: [wide], hotkeys: kokoHotkeys)
        ),
    ]

    @Test(arguments: saves)
    func `a save writes koko's values of the fields it names and keeps a hand edit to the others`(
        fields: Set<SettingsField>, expected: UserSettings
    ) async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        _ = file.load { _ in nil }
        try writeFile(SettingsCodec.encode(Self.handEdited))

        try await file.save(Self.koko, fields: fields)

        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == expected)
        #expect(LiveSettingsFile(folder: folder).load { _ in nil } == expected)
    }

    @Test func `saving over an unreadable file writes the settings koko has`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        _ = file.load { _ in nil }
        try writeFile(Data("not json".utf8))
        let saved = UserSettings(barTopInset: 30, templates: [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])])

        try await file.save(saved, fields: [.templates])

        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == saved)
    }

    @Test func `a corrupt file is set aside as bad and the built-in settings replace it, without the defaults keys`()
        throws
    {
        defer { removeFolder() }
        try writeFile(Data("not json".utf8))
        var keysRead: [String] = []

        let settings = LiveSettingsFile(folder: folder).load { key in
            keysRead.append(key)
            return "#000000"
        }

        #expect(settings == UserSettings())
        #expect(keysRead.isEmpty)
        #expect(try Data(contentsOf: folder.appending(path: "settings.json.bad")) == Data("not json".utf8))
        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == UserSettings())
    }

    @Test func `a corrupt file that cannot be set aside is left as it is`() throws {
        // A read-only `.bad` folder holding a file cannot be removed, so the move fails.
        let bad = folder.appending(path: "settings.json.bad", directoryHint: .isDirectory)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bad.path)
            removeFolder()
        }
        try writeFile(Data("not json".utf8))
        try FileManager.default.createDirectory(at: bad, withIntermediateDirectories: true)
        try Data().write(to: bad.appending(path: "kept"))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: bad.path)

        let settings = LiveSettingsFile(folder: folder).load { _ in nil }

        #expect(settings == UserSettings())
        #expect(try Data(contentsOf: settingsURL) == Data("not json".utf8))
    }

    @Test func `with no file and a folder that cannot be written the copied settings are still returned`() throws {
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            removeFolder()
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)

        let settings = LiveSettingsFile(folder: folder).load { key in key == "barTopInset" ? NSNumber(value: 40) : nil }

        #expect(settings == UserSettings(focusBorderColor: FocusBorderSettings.defaultColor, barTopInset: 40))
        #expect(!FileManager.default.fileExists(atPath: settingsURL.path))
    }
}
