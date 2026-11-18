/// What the setup window shows: a pure projection of the trust and the
/// native-tiling state, a sibling of the status menu model.
package struct SetupWindowModel: Equatable, Sendable {
    /// One part of the setup window, in the order it is drawn.
    package enum Section: Hashable, Sendable {
        /// Why koko needs Accessibility, with the buttons that help grant it.
        case accessibility
        /// Where to turn off macOS's own window tiling (OQ-14).
        case nativeTiling
    }

    package let sections: [Section]

    package init(trust: AccessibilityTrust, isNativeTilingOn: Bool) {
        var sections: [Section] = []
        if trust != .trusted { sections.append(.accessibility) }
        if isNativeTilingOn { sections.append(.nativeTiling) }
        self.sections = sections
    }
}
