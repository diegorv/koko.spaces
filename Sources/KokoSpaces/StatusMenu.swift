import KokoCore
import KokoPlatform
import SwiftUI

/// The menu's rows, drawn from the status menu model.
struct StatusMenu: View {
    let engine: Engine
    let quit: () -> Void

    var body: some View {
        ForEach(StatusMenuModel(state: engine.state).items, id: \.self) { item in
            switch item {
            case .workspace(let row):
                // Display-only: the constant binding draws the checkmark and ignores clicks.
                let toggle = Toggle(row.title, isOn: .constant(row.isChecked))
                if let key = row.shortcutKey {
                    toggle.keyboardShortcut(KeyEquivalent(key), modifiers: [.control, .option, .command])
                } else {
                    toggle
                }
            case .quit:
                Divider()
                Button("Quit", action: quit)
                    .keyboardShortcut("q")
            }
        }
    }
}
