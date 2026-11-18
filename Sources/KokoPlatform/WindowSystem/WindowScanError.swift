/// Why the scan gave up on an app (SW-27).
package enum WindowScanError: Error, Equatable {
    /// The app's read did not finish within `WindowScan.answerTimeout`.
    case timedOut
}
