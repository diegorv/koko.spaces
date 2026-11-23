/// What only the running app knows, for the read model it answers
/// `koko state` with. The Engine builds it; with none, the read model is
/// the one `koko state` prints from `state.json`.
package struct ReadModelLiveInputs: Equatable, Sendable {
    /// The Engine's revision token, `"<pid>:<counter>"`.
    package let revision: String
    package let pid: Int32
    package let trust: AccessibilityTrust
    /// The name macOS gives each connected display; a display with no entry
    /// is printed with `name: null`.
    package let displayNames: [DisplayID: String]

    package init(revision: String, pid: Int32, trust: AccessibilityTrust, displayNames: [DisplayID: String]) {
        self.revision = revision
        self.pid = pid
        self.trust = trust
        self.displayNames = displayNames
    }
}
