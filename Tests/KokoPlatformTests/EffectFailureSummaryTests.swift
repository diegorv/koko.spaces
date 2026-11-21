import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

private let window = WindowKey(rawValue: 7)
private let binding = LiveBinding(pid: 412, processStart: 1000, windowID: 88)

struct EffectFailureSummaryTests {
    @Test(arguments: [
        (
            Effect.restore(window: window, binding: binding, frame: Frame(x: 0, y: 0, width: 800, height: 600)),
            "restore of window 7 (com.apple.Safari)"
        ),
        (
            Effect.park(window: window, binding: binding, position: CGPoint(x: 1511, y: 981)),
            "park of window 7 (com.apple.Safari)"
        ),
        (Effect.focus(window: window, binding: binding), "focus of window 7 (com.apple.Safari)"),
    ])
    func `a failed window effect names its kind, its window key and its app`(effect: Effect, summary: String) {
        #expect(effect.failureSummary(app: BundleID(rawValue: "com.apple.Safari")) == summary)
    }

    @Test func `a window effect whose app is gone says the app is unknown`() {
        #expect(
            Effect.focus(window: window, binding: binding).failureSummary(app: nil) == "focus of window 7 (unknown app)"
        )
    }

    @Test func `a failed app activation names the app it activates`() {
        #expect(Effect.activateApp(.finder).failureSummary(app: nil) == "activateApp of com.apple.finder")
    }
}
