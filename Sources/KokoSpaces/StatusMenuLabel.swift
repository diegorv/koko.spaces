import KokoCore
import KokoPlatform
import SwiftUI

/// The menu bar item: koko's glyph next to the active workspace's name.
struct StatusMenuLabel: View {
    let engine: Engine

    var body: some View {
        // SF Symbols render as template images, so the glyph follows the menu bar's appearance.
        Image(systemName: "square.split.2x1")
        Text(StatusMenuModel(state: engine.state).label)
    }
}
