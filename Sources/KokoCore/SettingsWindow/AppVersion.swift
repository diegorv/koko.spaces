/// koko's version and build, as the app bundle's Info.plist states them, for
/// the Settings window's footer.
package struct AppVersion: Equatable, Sendable {
    /// `CFBundleShortVersionString`, as "0.1.0".
    package let shortVersion: String?
    /// `CFBundleVersion`, as "1".
    package let build: String?

    package init(shortVersion: String?, build: String?) {
        self.shortVersion = shortVersion
        self.build = build
    }

    /// Reads both keys from an Info.plist dictionary; a key that is missing or
    /// not text is nil. Nil when koko runs outside its app bundle.
    package init(infoDictionary: [String: Any]?) {
        self.init(
            shortVersion: infoDictionary?["CFBundleShortVersionString"] as? String,
            build: infoDictionary?["CFBundleVersion"] as? String)
    }

    /// "Version 0.1.0 (1)": "unknown" for a missing short version, and a
    /// missing build left out.
    package var text: String {
        "Version \(shortVersion ?? "unknown")" + (build.map { " (\($0))" } ?? "")
    }
}
