import AppKit
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct LiveNativeTilingDetectorTests {
    private static let allOff = [
        "EnableTilingByEdgeDrag": false, "EnableTopTilingByEdgeDrag": false, "EnableTilingOptionAccelerator": false,
    ]

    private let appCenter = NotificationCenter()

    @Test func `all three options off reads as off`() {
        let detector = LiveNativeTilingDetector(defaults: FakeDefaultsReader(values: Self.allOff), appCenter: appCenter)

        #expect(!detector.isTilingOn)
    }

    @Test(arguments: ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator"])
    func `any one option on reads as on`(key: String) {
        var values = Self.allOff
        values[key] = true
        let detector = LiveNativeTilingDetector(defaults: FakeDefaultsReader(values: values), appCenter: appCenter)

        #expect(detector.isTilingOn)
    }

    @Test(arguments: ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator"])
    func `an absent key reads as on`(key: String) {
        var values = Self.allOff
        values[key] = nil
        let detector = LiveNativeTilingDetector(defaults: FakeDefaultsReader(values: values), appCenter: appCenter)

        #expect(detector.isTilingOn)
    }

    @Test func `an empty domain reads as on`() {
        let detector = LiveNativeTilingDetector(defaults: FakeDefaultsReader(values: [:]), appCenter: appCenter)

        #expect(detector.isTilingOn)
    }

    @Test func `the setting is reported at start and again when koko becomes active and it changed`() {
        final class Defaults: DefaultsReader {
            var values: [String: Bool] = [:]
            func bool(forKey key: String) -> Bool? { values[key] }
        }
        let defaults = Defaults()
        let detector = LiveNativeTilingDetector(defaults: defaults, appCenter: appCenter)
        var reported: [Bool] = []

        detector.start { reported.append($0) }
        appCenter.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        defaults.values = Self.allOff
        appCenter.post(name: NSApplication.didBecomeActiveNotification, object: nil)

        #expect(reported == [true, false])
    }

    @Test func `turning tiling on or off while koko runs shows or hides the menu row the next time the menu opens`() {
        let defaults = FakeDefaultsReader(values: Self.allOff)
        let detector = LiveNativeTilingDetector(defaults: defaults, appCenter: appCenter)
        var isOn = false
        detector.start { isOn = $0 }
        func showsRow() -> Bool {
            StatusMenuModel(state: WorkspaceState(), trust: .trusted, isNativeTilingOn: isOn, loginItem: .notRegistered)
                .items.contains(.nativeTilingOn)
        }
        #expect(!showsRow())

        defaults.values["EnableTilingByEdgeDrag"] = true
        #expect(!showsRow())
        appCenter.post(name: NSMenu.didBeginTrackingNotification, object: nil)
        #expect(showsRow())

        defaults.values = Self.allOff
        appCenter.post(name: NSMenu.didBeginTrackingNotification, object: nil)
        #expect(!showsRow())
    }
}
