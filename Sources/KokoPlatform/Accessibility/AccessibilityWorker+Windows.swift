import KokoCore

extension AccessibilityWorker {
    /// The app's window candidates, read on its thread.
    ///
    /// - Parameter layers: the CoreGraphics layer of each of the app's listed
    ///   windows, by window id.
    package func windowCandidates(isAppHidden: Bool, layers: [UInt32: Int]) async throws -> [WindowCandidate] {
        try await run { app in
            try AccessibilityElement.windowCandidates(ofApp: app, isAppHidden: isAppHidden, layers: layers)
        }
    }
}
