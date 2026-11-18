import KokoCore
import KokoPlatform
import Testing

struct AppAnswerReadingTests {
    private static let window = WindowCandidate(
        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
        frame: Frame(x: 40, y: 60, width: 800, height: 500))
    private static let otherWindow = WindowCandidate(
        role: "AXWindow", subrole: "AXStandardWindow", windowID: 12,
        frame: Frame(x: 600, y: 200, width: 800, height: 500))

    @Test(arguments: [WindowScanError.timedOut, AccessibilityError.cannotComplete] as [any Error])
    func `a read that failed is not answering, never an app with no windows`(error: any Error) {
        #expect(AppAnswer(reading: .failure(error)) == .notAnswering)
    }

    @Test(arguments: [[window, otherWindow], []])
    func `a read that succeeded is answered with exactly the windows read`(windows: [WindowCandidate]) {
        #expect(AppAnswer(reading: .success(windows)) == .answered(windows))
    }
}
