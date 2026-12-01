import Foundation
import KokoCore
import KokoPlatform

@main enum SettingsFieldIsolation {
    static func main() async throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: directory) }
        let preferences = LiveSettingsFile(folder: directory)
        var settings = UserSettings(profiles: [
            DisplayProfile(name: "Studio", rules: [SlotRule(slot: "wide", nameContains: "DELL")], preferredDisplays: [2: "wide"]),
            DisplayProfile(name: "Home", rules: [SlotRule(slot: "left", nameContains: "LG")], preferredDisplays: [6: "left"])
        ], activeProfile: "Studio")
        try SettingsCodec.encode(settings).write(to: preferences.url)
        settings = preferences.load { _ in nil }
        var object = try JSONSerialization.jsonObject(with: Data(contentsOf: preferences.url)) as! [String: Any]
        var profiles = object["profiles"] as! [[String: Any]]
        var rules = profiles[1]["rules"] as! [[String: Any]]
        rules[0]["uuids"] = "a display identifier typed as text instead of an array"
        profiles[1]["rules"] = rules
        object["profiles"] = profiles
        try JSONSerialization.data(withJSONObject: object).write(to: preferences.url)
        settings.focusBorderWidth = 6
        try await preferences.save(settings, fields: [.focusBorderWidth])
        let after = try JSONSerialization.jsonObject(with: Data(contentsOf: preferences.url)) as! [String: Any]
        let retained = (after["profiles"] as? [[String: Any]])?.count ?? 0
        print("profiles before: \(profiles.count), after border change: \(retained); active profile: \(after["activeProfile"] ?? "absent"); backup: \(files.fileExists(atPath: preferences.badURL.path))")
        guard retained == profiles.count else { exit(1) }
    }
}
