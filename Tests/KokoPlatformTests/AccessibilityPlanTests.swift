import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

struct AccessibilityPlanTests {
    private let frame = Frame(x: 40, y: 60, width: 800, height: 500)

    @Test
    func `a restore turns the flag off, sets the size, the position and the size again, then turns the flag back on`() {
        #expect(
            AccessibilityPlan.restore(to: frame, isEnhancedUserInterfaceOn: true) == [
                .setEnhancedUserInterface(false),
                .setSize(CGSize(width: 800, height: 500)),
                .setPosition(CGPoint(x: 40, y: 60)),
                .setSize(CGSize(width: 800, height: 500)),
                .setEnhancedUserInterface(true),
            ])
    }

    @Test func `a restore leaves the flag alone when it was already off`() {
        #expect(
            AccessibilityPlan.restore(to: frame, isEnhancedUserInterfaceOn: false) == [
                .setSize(CGSize(width: 800, height: 500)),
                .setPosition(CGPoint(x: 40, y: 60)),
                .setSize(CGSize(width: 800, height: 500)),
            ])
    }

    @Test func `a park is one position step`() {
        #expect(AccessibilityPlan.park(at: CGPoint(x: 1511, y: 981)) == [.setPosition(CGPoint(x: 1511, y: 981))])
    }

    @Test func `a focus raises the window, then activates its app`() {
        #expect(AccessibilityPlan.focus == [.raise, .activateApp])
    }
}
