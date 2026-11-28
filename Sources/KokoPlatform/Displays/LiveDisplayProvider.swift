// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/ScreenIdentity.swift (uuid(forIndex:));
// the legacy index keys and fallbacks are removed.
import AppKit
import KokoCore

/// Reads the connected displays from AppKit and identifies each by its
/// CoreGraphics UUID.
package struct LiveDisplayProvider: DisplayProvider {
    /// Points taken off the top of every visible frame, for the owner's status bar.
    private let topInset: Double

    package init(topInset: Double = 0) {
        self.topInset = topInset
    }

    package func currentDisplays() -> [Display] {
        guard let main = NSScreen.screens.first else { return [] }
        return Self.identifiedScreens().map { screen, id, frame in
            let visible = Frame(CoordinateFlip.flip(screen.visibleFrame, mainDisplayHeight: main.frame.height))
            let cut = visible.insetTop(by: topInset)
            return Display(
                id: id, frame: frame, visibleFrame: cut, isMain: screen == main, barTopInset: cut.y - visible.y,
                name: screen.localizedName, isBuiltIn: Self.isBuiltIn(screen))
        }
    }

    /// The name macOS gives each connected display (`NSScreen.localizedName`),
    /// by the id `currentDisplays()` gives it.
    package static func names() -> [DisplayID: String] {
        Dictionary(
            identifiedScreens().map { screen, id, _ in (id, screen.localizedName) },
            uniquingKeysWith: { first, _ in first })
    }

    /// The screens that report a UUID, each with its id and its frame in the
    /// core's coordinate space.
    private static func identifiedScreens() -> [(screen: NSScreen, id: DisplayID, frame: Frame)] {
        // The first screen is the one that carries the menu bar, whatever has focus.
        let screens = NSScreen.screens
        guard let main = screens.first else { return [] }
        let mainHeight = main.frame.height
        // A display that reports no UUID cannot be identified, so it is left out.
        let identified = screens.compactMap { screen in Self.uuid(of: screen).map { (uuid: $0, screen: screen) } }
        let frames = identified.map { Frame(CoordinateFlip.flip($0.screen.frame, mainDisplayHeight: mainHeight)) }
        let ids = DisplayID.identify(zip(identified, frames).map { (uuid: $0.uuid, frame: $1) })
        return identified.indices.map { (identified[$0].screen, ids[$0], frames[$0]) }
    }

    /// The screen is the Mac's own panel (`CGDisplayIsBuiltin`).
    private static func isBuiltIn(_ screen: NSScreen) -> Bool {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return false
        }
        return CGDisplayIsBuiltin(CGDirectDisplayID(number.uint32Value)) != 0
    }

    /// The screen's CoreGraphics UUID, nil when it reports none.
    /// `PanelPlacement` reads it too, so a panel's screen is matched by the
    /// same UUID.
    static func uuid(of screen: NSScreen) -> String? {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
            let uuid = CGDisplayCreateUUIDFromDisplayID(CGDirectDisplayID(number.uint32Value))?.takeRetainedValue()
        else { return nil }
        return CFUUIDCreateString(nil, uuid) as String
    }
}
