import KokoCore
import KokoPlatform
import SwiftUI

/// The Debug submenu: the tracked windows, drawn from the debug window list,
/// and the platform probes, enabled only while koko is trusted.
struct DebugMenu: View {
    let engine: Engine
    let probes: DebugProbes

    var body: some View {
        Menu("Debug") {
            let rows = DebugWindowList(state: engine.state).rows
            Section("Tracked windows") {
                if rows.isEmpty {
                    Text("No tracked windows")
                } else {
                    // Display-only rows.
                    ForEach(rows, id: \.self) { Text($0.text) }
                }
            }
            Section("Platform probes") {
                Button("Register hotkeys", action: probes.registerHotkeys)
                Button("Listen to the mouse", action: probes.listenToTheMouse)
                Button("Move the front window", action: probes.moveTheFrontWindow)
            }
            .disabled(engine.trust != .trusted)
        }
    }
}
