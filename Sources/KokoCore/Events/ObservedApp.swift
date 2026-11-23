/// One running app in an observation, with its Accessibility answer.
package struct ObservedApp: Equatable, Sendable {
    package var bundleID: BundleID
    /// The name the app shows the user (its localized name), when macOS
    /// gives one; the bundle id stands in for it otherwise.
    package var name: String?
    package var pid: Int32
    /// The process start time, in seconds; part of each window's live binding.
    package var processStart: Double
    package var activationPolicy: ActivationPolicy
    /// koko's own process; its windows are never managed.
    package var isKoko: Bool
    package var answer: AppAnswer

    package init(
        bundleID: BundleID, pid: Int32, processStart: Double, activationPolicy: ActivationPolicy, isKoko: Bool,
        answer: AppAnswer, name: String? = nil
    ) {
        self.bundleID = bundleID
        self.name = name
        self.pid = pid
        self.processStart = processStart
        self.activationPolicy = activationPolicy
        self.isKoko = isKoko
        self.answer = answer
    }
}
