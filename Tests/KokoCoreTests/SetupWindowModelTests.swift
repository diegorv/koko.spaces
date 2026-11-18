import KokoCore
import Testing

struct SetupWindowModelTests {
    @Test(arguments: [
        (AccessibilityTrust.untrusted, false, [SetupWindowModel.Section.accessibility]),
        (.revoked, false, [.accessibility]),
        (.trusted, false, []),
        (.untrusted, true, [.accessibility, .nativeTiling]),
        (.revoked, true, [.accessibility, .nativeTiling]),
        (.trusted, true, [.nativeTiling]),
    ])
    func `the Accessibility section shows only while untrusted and the tiling section only while tiling is on`(
        trust: AccessibilityTrust, isNativeTilingOn: Bool, sections: [SetupWindowModel.Section]
    ) {
        #expect(SetupWindowModel(trust: trust, isNativeTilingOn: isNativeTilingOn).sections == sections)
    }
}
