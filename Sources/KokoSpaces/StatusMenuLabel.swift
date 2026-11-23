import KokoCore
import KokoPlatform
import SwiftUI

/// The menu bar item: koko's glyph, or a warning glyph while untrusted, next
/// to the workspaces the displays show, main display first.
struct StatusMenuLabel: View {
    let engine: Engine

    var body: some View {
        let model = StatusMenuModel(
            state: engine.state, trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn)
        // SF Symbols render as template images, so the glyph follows the menu bar's appearance.
        HStack {
            Image(systemName: model.showsWarning ? "exclamationmark.triangle" : "square.split.2x1")
            Text(model.label)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.accessibilityLabel)
    }
}
