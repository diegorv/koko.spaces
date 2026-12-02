import ApplicationServices

/// Why an Accessibility read of an app gave nothing usable (SW-27).
package enum AccessibilityError: Error, Equatable {
    /// The app did not answer in time: what a messaging timeout returns (SW-6).
    case cannotComplete
    /// Any other Accessibility error, by its `AXError` code.
    case failed(code: Int32)

    init(_ error: AXError) {
        self = error == .cannotComplete ? .cannotComplete : .failed(code: error.rawValue)
    }
}

// Without this the bridged NSError code is the Swift case index, so the
// "effect not carried out" line would log 0 or 1 instead of the AXError code.
extension AccessibilityError: CustomNSError {
    package var errorCode: Int {
        switch self {
        case .cannotComplete: Int(AXError.cannotComplete.rawValue)
        case .failed(let code): Int(code)
        }
    }
}
