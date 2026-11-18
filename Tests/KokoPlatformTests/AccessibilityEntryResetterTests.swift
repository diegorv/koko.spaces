import KokoPlatform
import Testing

@MainActor
struct AccessibilityEntryResetterTests {
    private let resetter = FakeAccessibilityEntryResetter()

    @Test func `the reset runs only after the confirmation is answered yes`() {
        var asked = 0

        resetter.resetEntryAfterConfirming {
            asked += 1
            #expect(resetter.resets == 0)
            return true
        }

        #expect(asked == 1)
        #expect(resetter.resets == 1)
    }

    @Test func `cancelling the confirmation resets nothing`() {
        resetter.resetEntryAfterConfirming { false }

        #expect(resetter.resets == 0)
    }
}
