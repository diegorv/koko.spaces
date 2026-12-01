import AppKit
import KokoCore
import KokoPlatform
import Testing

/// Where the focus border's panel goes on each display of arrangement A,
/// with the frames from the owner's hand check of 2026-11-22.
@MainActor
struct FocusBorderTests {
    private let mainDisplayHeight = OwnerDisplays.arrangementA[0].frame.height
    private let width: CGFloat = 4

    @Test func `a window on the MacBook gets a panel outset by the whole width around it`() {
        let chrome = CGRect(x: 0, y: 87, width: 1_470, height: 803)

        let frame = FocusBorder.panelFrame(around: chrome, width: width, mainDisplayHeight: mainDisplayHeight)

        #expect(frame == CGRect(x: -4, y: 62, width: 1_478, height: 811))
    }

    @Test func `a window on the AW2724HF above the MacBook gets a panel above the MacBook`() {
        let spotify = CGRect(x: -242, y: -996, width: 960, height: 996)

        let frame = FocusBorder.panelFrame(around: spotify, width: width, mainDisplayHeight: mainDisplayHeight)

        #expect(frame == CGRect(x: -246, y: 952, width: 968, height: 1_004))
    }

    /// AppKit constrains a visible panel's new frame to the screen it is on:
    /// the border moving from the MacBook to a window on the AW2724HF, whose
    /// outer edge reaches 2 pt into the MacBook, was pulled down to y 0.
    @Test func `the panel keeps a frame on the AW2724HF when constrained to the MacBook's screen`() throws {
        let mainScreen = try #require(NSScreen.screens.first)
        let panel = FocusBorderPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let frame = CGRect(x: -244, y: 954, width: 964, height: 1_000)

        #expect(panel.constrainFrameRect(frame, to: mainScreen) == frame)
    }
}
