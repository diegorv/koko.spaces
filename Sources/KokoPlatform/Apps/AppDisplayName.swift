import AppKit
import KokoCore

/// The name macOS shows for an app, shared by the bar's snapshot, `koko
/// state` and the Settings window, and the app's icon.
package enum AppDisplayName {
    /// The running app's name (what `lsappinfo` reports as `LSDisplayName`),
    /// else the app bundle's display name; nil when the app is not installed.
    @MainActor package static func of(_ bundleID: BundleID) -> String? {
        if let name = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID.rawValue).first?
            .localizedName
        {
            return name
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID.rawValue),
            let bundle = Bundle(url: url)
        else { return nil }
        // `object(forInfoDictionaryKey:)` prefers the localized value.
        return bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
    }

    /// The installed app's icon; nil when the app is not installed.
    @MainActor package static func icon(_ bundleID: BundleID) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID.rawValue) else {
            return nil
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
