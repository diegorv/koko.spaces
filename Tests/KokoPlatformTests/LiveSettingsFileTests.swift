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

    @Test func `with no file and no defaults keys the built-in settings are written`() throws {
        defer { removeFolder() }

        let settings = LiveSettingsFile(folder: folder).load { _ in nil }

        #expect(settings == UserSettings())
        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == UserSettings())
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

    @Test func `saved settings, templates included, are what the next launch reads`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        try writeFile(SettingsCodec.encode(UserSettings(focusBorderColor: orange, barTopInset: 30)))
        var saved = file.load { _ in nil }
        saved.templates = [Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])]

        await file.save(saved)

        #expect(LiveSettingsFile(folder: folder).load { _ in "#000000" } == saved)
    }

    @Test func `a hand edit made after launch survives saving a template`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        let atLaunch = file.load { _ in nil }
        try writeFile(SettingsCodec.encode(UserSettings(focusBorderColor: orange, barTopInset: 30)))
        let wide = Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])
        var withTemplate = atLaunch
        withTemplate.templates = [wide]

        await file.save(withTemplate)

        let expected = UserSettings(focusBorderColor: orange, barTopInset: 30, templates: [wide])
        #expect(try SettingsCodec.decode(Data(contentsOf: settingsURL)) == expected)
    }

    @Test func `saving over an unreadable file writes the settings koko has`() async throws {
        defer { removeFolder() }
        let file = LiveSettingsFile(folder: folder)
        _ = file.load { _ in nil }
        try writeFile(Data("not json".utf8))
        let saved = UserSettings(barTopInset: 30, templates: [Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])])

        await file.save(saved)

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

        #expect(settings == UserSettings(barTopInset: 40))
        #expect(!FileManager.default.fileExists(atPath: settingsURL.path))
    }
}
