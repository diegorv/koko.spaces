/// koko's version, build and commit, as the app bundle's Info.plist states them, for
/// the Settings window's footer and the command socket's `app`.
package struct AppVersion: Equatable, Sendable {
    /// `CFBundleShortVersionString`, as "0.1.0".
    package let shortVersion: String?
    /// `CFBundleVersion`, the total commit count in a bundle `scripts/bundle.sh` made.
    package let build: String?
    /// `KokoGitCommit`, the short HEAD hash captured when assembling the bundle.
    package let gitCommit: String?

    package init(shortVersion: String?, build: String?, gitCommit: String? = nil) {
        self.shortVersion = shortVersion
        self.build = build
        self.gitCommit = gitCommit
    }

    /// Reads the keys from an Info.plist dictionary; a key that is missing or
    /// not text is nil. Nil when koko runs outside its app bundle.
    package init(infoDictionary: [String: Any]?) {
        self.init(
            shortVersion: infoDictionary?["CFBundleShortVersionString"] as? String,
            build: infoDictionary?["CFBundleVersion"] as? String,
            gitCommit: infoDictionary?["KokoGitCommit"] as? String)
    }

    /// "Version 0.1.0-b25a154", falling back to the build when no commit is available.
    package var text: String {
        "Version \(wireText ?? "unknown")"
    }

    /// The same version in the app's replies and in the `koko` binary, so the two
    /// compare. Uses the commit when available, otherwise the build; nil when
    /// all metadata is missing (a `swift run` build).
    package var wireText: String? {
        guard shortVersion != nil || build != nil || gitCommit != nil else { return nil }
        if let gitCommit {
            return "\(shortVersion ?? "unknown")-\(gitCommit)"
        }
        return (shortVersion ?? "unknown") + (build.map { " (\($0))" } ?? "")
    }
}
