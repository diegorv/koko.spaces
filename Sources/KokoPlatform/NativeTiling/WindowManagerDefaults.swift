import CoreFoundation

/// Reads the `com.apple.WindowManager` domain, where macOS keeps the Desktop &
/// Dock tiling settings. Read-only: koko never changes them (OQ-14).
package struct WindowManagerDefaults: DefaultsReader {
    private static let domain = "com.apple.WindowManager"

    package init() {}

    package func bool(forKey key: String) -> Bool? {
        CFPreferencesCopyAppValue(key as CFString, Self.domain as CFString) as? Bool
    }
}
