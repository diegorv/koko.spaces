import AppKit
import KokoCore

/// Where the build-mode panel and the name prompt open: on the screen their
/// model's display names, at MVP 02's placement on that screen. Everything
/// but the read of `NSScreen.screens` is pure, in AppKit's coordinate space
/// (origin at the main display's bottom-left, y up), which `NSWindow` frames use.
package enum PanelPlacement {
    package enum Panel: Sendable {
        /// Centred, its top 12 pt below the top of the visible frame.
        case buildPanel
        /// Centred, its top a quarter of the visible frame's height down, like Spotlight.
        case namePrompt
    }

    /// A screen as AppKit reports it.
    package struct Screen: Equatable, Sendable {
        /// Its CoreGraphics UUID, nil when it reports none.
        package let uuid: String?
        package let frame: CGRect
        package let visibleFrame: CGRect

        package init(uuid: String?, frame: CGRect, visibleFrame: CGRect) {
            self.uuid = uuid
            self.frame = frame
            self.visibleFrame = visibleFrame
        }
    }

    /// The index in `screens` of the one `display` names, identified as
    /// `LiveDisplayProvider` identifies displays: screens without a UUID left
    /// out, the rest told apart by `DisplayID.identify` in the core's space.
    /// The first screen, the one with the menu bar, when none matches; nil
    /// when there is no screen.
    package static func index(of display: DisplayID, in screens: [Screen]) -> Int? {
        guard let main = screens.first else { return nil }
        let identified = screens.indices.compactMap { index in screens[index].uuid.map { (index: index, uuid: $0) } }
        let ids = DisplayID.identify(
            identified.map { screen in
                (
                    uuid: screen.uuid,
                    frame: Frame(CoordinateFlip.flip(screens[screen.index].frame, mainDisplayHeight: main.frame.height))
                )
            })
        return zip(identified, ids).first { $0.1 == display }?.0.index ?? 0
    }

    /// The top-left point, in AppKit space, of a `panel` of `size` on the
    /// screen `display` names (the first screen when none matches); nil when
    /// there is no screen.
    package static func topLeft(of panel: Panel, size: CGSize, on display: DisplayID, among screens: [Screen])
        -> CGPoint?
    {
        guard let index = index(of: display, in: screens) else { return nil }
        let visible = screens[index].visibleFrame
        let top =
            switch panel {
            case .buildPanel: visible.maxY - 12
            case .namePrompt: visible.maxY - visible.height / 4
            }
        return CGPoint(x: visible.midX - size.width / 2, y: top)
    }

    /// `topLeft(of:size:on:among:)` over the connected screens.
    @MainActor package static func topLeft(of panel: Panel, size: CGSize, on display: DisplayID) -> CGPoint? {
        let screens = NSScreen.screens.map { screen in
            Screen(uuid: LiveDisplayProvider.uuid(of: screen), frame: screen.frame, visibleFrame: screen.visibleFrame)
        }
        return topLeft(of: panel, size: size, on: display, among: screens)
    }
}
