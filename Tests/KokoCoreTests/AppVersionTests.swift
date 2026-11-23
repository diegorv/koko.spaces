import Foundation
import KokoCore
import Testing

struct AppVersionTests {
    @Test func `the short version and the build come from their Info.plist keys`() {
        let version = AppVersion(infoDictionary: [
            "CFBundleShortVersionString": "2.3.4", "CFBundleVersion": "56", "CFBundleName": "koko.spaces",
        ])

        #expect(version == AppVersion(shortVersion: "2.3.4", build: "56"))
        #expect(version.text == "Version 2.3.4 (56)")
    }

    @Test(arguments: [
        ([String: String]?.none, "Version unknown"),
        (["CFBundleVersion": "56"], "Version unknown (56)"),
        (["CFBundleShortVersionString": "2.3.4"], "Version 2.3.4"),
    ])
    func `a missing short version reads as unknown and a missing build is left out`(
        info: [String: String]?, text: String
    ) {
        #expect(AppVersion(infoDictionary: info).text == text)
    }

    @Test func `a key that is not text counts as missing`() {
        let version = AppVersion(infoDictionary: ["CFBundleShortVersionString": 2, "CFBundleVersion": 56])

        #expect(version == AppVersion(shortVersion: nil, build: nil))
    }

    @Test func `the app bundle's Info.plist carries both keys`() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Bundle/Info.plist")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)

        let version = AppVersion(infoDictionary: plist as? [String: Any])

        #expect(version.shortVersion != nil)
        #expect(version.build != nil)
    }

    @Test(arguments: [
        (AppVersion(shortVersion: "0.4.0", build: "57"), "0.4.0 (57)"),
        (AppVersion(shortVersion: "0.4.0", build: nil), "0.4.0"),
        (AppVersion(shortVersion: nil, build: "57"), "unknown (57)"),
    ])
    func `the wire text is the short version and the build`(version: AppVersion, wireText: String) {
        #expect(version.wireText == wireText)
    }

    @Test func `a build with neither key has no wire text`() {
        #expect(AppVersion(shortVersion: nil, build: nil).wireText == nil)
    }
}
