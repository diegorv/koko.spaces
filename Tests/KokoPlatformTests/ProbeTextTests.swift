import KokoPlatform
import Testing

struct ProbeTextTests {
    @Test func `a pressed hotkey names its keys`() {
        #expect(ProbeText.pressed("⌃⌥⌘1") == "⌃⌥⌘1 pressed")
        #expect(ProbeText.pressed("Esc") == "Esc pressed")
    }

    @Test func `a failed registration names the hotkey and its status code`() {
        #expect(ProbeText.notRegistered("⌃⌥⌘1", status: -9878) == "⌃⌥⌘1 not registered (status -9878)")
        #expect(ProbeText.notRegistered("Esc", status: -50) == "Esc not registered (status -50)")
    }

    @Test func `the mouse report gives the counts and whether ⇧ was seen during a drag`() {
        #expect(
            ProbeText.mouse(MouseProbeCounts(downs: 3, drags: 12, isShiftSeen: true))
                == "Mouse: 3 downs, 12 drags, ⇧ seen")
        #expect(
            ProbeText.mouse(MouseProbeCounts(downs: 0, drags: 0, isShiftSeen: false))
                == "Mouse: 0 downs, 0 drags, ⇧ not seen")
        #expect(ProbeText.mouseTapNotCreated == "Mouse tap not created")
    }

    @Test func `a move names the window, and a refused move gives the AX error`() {
        #expect(ProbeText.moved(windowID: 11) == "Moved window 11 by 20 pt and back")
        #expect(ProbeText.moveFailed(.failed(code: -25200)) == "Move failed: AX error -25200")
        #expect(ProbeText.moveFailed(.cannotComplete) == "Move failed: AX error -25204")
        #expect(ProbeText.noFrontWindow == "No tracked window in front")
        #expect(ProbeText.windowListUnavailable == "Window list unavailable")
    }
}
