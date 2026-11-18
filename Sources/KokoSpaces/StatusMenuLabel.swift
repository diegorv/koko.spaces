import KokoCore
import KokoPlatform
import SwiftUI

/// The menu bar item: koko's glyph, or a warning glyph while untrusted, next
/// to the active workspace's name.
struct StatusMenuLabel: View {
    let engine: Engine
    let launchAtLogin: LaunchAtLogin

    var body: some View {
        let model = StatusMenuModel(
            state: engine.state, trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn,
            loginItem: launchAtLogin.status)
        // SF Symbols render as template images, so the glyph follows the menu bar's appearance.
        Image(systemName: model.showsWarning ? "exclamationmark.triangle" : "square.split.2x1")
        Text(model.label)
    }
}
