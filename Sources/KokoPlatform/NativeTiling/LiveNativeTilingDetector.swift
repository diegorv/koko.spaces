import AppKit

/// Reads the Desktop & Dock tiling options of macOS 15 and later (tile by
/// dragging to a screen edge, tile while holding ⌥) at start and whenever
/// koko becomes active.
@MainActor
package final class LiveNativeTilingDetector: NativeTilingDetector {
    /// The defaults keys of the tiling options. From memory: the platform
    /// check (Issue 07) confirms them.
    package static let keys = ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator"]

    private let defaults: any DefaultsReader
    private let appCenter: NotificationCenter
    private var isOn: Bool?
    private var observer: (any NSObjectProtocol)?

    /// - Parameter appCenter: where koko's own activation is posted.
    package init(defaults: any DefaultsReader, appCenter: NotificationCenter = .default) {
        self.defaults = defaults
        self.appCenter = appCenter
    }

    isolated deinit {
        if let observer { appCenter.removeObserver(observer) }
    }

    /// Tiling counts as on when any option is on; an absent key means the
    /// option is on, which is macOS's default.
    package var isTilingOn: Bool {
        Self.keys.contains { defaults.bool(forKey: $0) ?? true }
    }

    package func start(onChange: @escaping @MainActor (Bool) -> Void) {
        // `.main`: the notification is then delivered on the main thread.
        observer = appCenter.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main)
        {
            [weak self] _ in
            MainActor.assumeIsolated { self?.read(onChange) }
        }
        read(onChange)
    }

    private func read(_ onChange: @MainActor (Bool) -> Void) {
        let now = isTilingOn
        guard now != isOn else { return }
        isOn = now
        onChange(now)
    }
}
