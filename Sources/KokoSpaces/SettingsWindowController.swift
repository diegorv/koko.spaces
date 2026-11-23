import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// Owns the Settings window (SW-17): one AppKit window hosting
/// `SettingsWindowView`, made on the first Settings… and shown again on every
/// later one, so it is never duplicated. Closing it leaves koko in the menu bar.
/// The view's page title becomes the window's title.
final class SettingsWindowController {
    private let engine: Engine
    private let hotkeys: HotkeyService
    private let launchAtLogin: LaunchAtLogin
    private let version: AppVersion
    private let navigation = SettingsNavigation()
    private var window: NSWindow?

    init(engine: Engine, hotkeys: HotkeyService, launchAtLogin: LaunchAtLogin, version: AppVersion) {
        self.engine = engine
        self.hotkeys = hotkeys
        self.launchAtLogin = launchAtLogin
        self.version = version
    }

    /// Brings the window to the front where the user left it, on `page`
    /// when one is given, else on the page last shown; centred only the
    /// first time.
    func show(page: SettingsWindowModel.Page? = nil) {
        if let page { navigation.page = page }
        let window = self.window ?? makeWindow()
        if self.window == nil { window.center() }
        self.window = window
        // SW-17: koko has no Dock icon and activation can be refused, so the
        // window is also ordered front regardless.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func makeWindow() -> NSWindow {
        let host = NSHostingController(
            rootView: SettingsWindowView(
                engine: engine, hotkeys: hotkeys, launchAtLogin: launchAtLogin, version: version,
                navigation: navigation))
        // The split view's toolbar and page title become the window's.
        host.sceneBridgingOptions = [.title, .toolbars]
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        return window
    }
}
