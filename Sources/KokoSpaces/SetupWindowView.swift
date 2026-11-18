import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The setup window's content, drawn from the setup window model.
struct SetupWindowView: View {
    /// Privacy & Security > Accessibility in System Settings.
    private static let accessibilitySettings =
        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"

    let engine: Engine
    let resetter: any AccessibilityEntryResetter

    var body: some View {
        let model = SetupWindowModel(trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn)
        VStack(alignment: .leading, spacing: 24) {
            ForEach(model.sections, id: \.self) { section in
                switch section {
                case .accessibility: accessibility
                case .nativeTiling: nativeTiling
                }
            }
        }
        .padding(24)
        .frame(width: 460, alignment: .leading)
    }

    private var accessibility: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accessibility permission").font(.headline)
            Text("koko.spaces needs Accessibility to move and park other apps' windows.")
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Open System Settings", action: openAccessibilitySettings)
                    .keyboardShortcut(.defaultAction)
                Button("Reveal koko.spaces in Finder", action: revealInFinder)
                Button("Reset entry…", action: askToResetEntry)
            }
        }
    }

    private var nativeTiling: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("macOS window tiling").font(.headline)
            Text(
                "macOS's own tiling grabs windows dragged to a screen edge or moved with ⌥ held, which fights koko's zones: turn off the window tiling options in System Settings > Desktop & Dock."
            )
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func openAccessibilitySettings() {
        guard let url = URL(string: Self.accessibilitySettings) else { return }
        NSWorkspace.shared.open(url)
    }

    private func revealInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    private func askToResetEntry() {
        resetter.resetEntryAfterConfirming {
            let alert = NSAlert()
            alert.messageText = "Reset the Accessibility entry of koko.spaces?"
            alert.informativeText =
                "koko.spaces leaves the Accessibility list, and only koko.spaces. Grant the permission again afterwards."
            alert.addButton(withTitle: "Reset")
            alert.addButton(withTitle: "Cancel")
            return alert.runModal() == .alertFirstButtonReturn
        }
    }
}
