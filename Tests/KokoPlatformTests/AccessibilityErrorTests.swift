import ApplicationServices
import Foundation
import KokoPlatform
import Testing

struct AccessibilityErrorTests {
    @Test(arguments: [
        (AccessibilityError.cannotComplete, AXError.cannotComplete.rawValue),
        (AccessibilityError.failed(code: AXError.failure.rawValue), AXError.failure.rawValue),
        (AccessibilityError.failed(code: AXError.invalidUIElement.rawValue), AXError.invalidUIElement.rawValue),
    ])
    func `its NSError code is the AXError code the app answered with`(error: AccessibilityError, code: Int32) {
        // The "effect not carried out" line logs the code of the error as an
        // `any Error`, bridged to NSError.
        let logged: any Error = error
        #expect((logged as NSError).code == Int(code))
    }
}
