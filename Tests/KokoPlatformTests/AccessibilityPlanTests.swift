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

    @Test(arguments: Trip.macBookToAW2724HF)
    func `a restore from the MacBook onto the AW2724HF ends at the whole frame, past the MacBook's right edge`(
        trip: Trip
    ) {
        var window = RecordedWindow(frame: trip.from, displays: trip.displays)
        window.carryOut(
            AccessibilityPlan.restore(
                to: trip.to, from: trip.from, displays: trip.displays, isEnhancedUserInterfaceOn: false))
        #expect(window.frame == trip.to)
    }

    @Test func `a restore from the AW2724HF back onto the MacBook ends at its frame`() {
        let from = Frame(x: 100, y: -900, width: 1500, height: 800)
        let to = Frame(x: 261, y: 165, width: 1148, height: 645)
        var window = RecordedWindow(frame: from, displays: Trip.arrangementA)
        window.carryOut(
            AccessibilityPlan.restore(to: to, from: from, displays: Trip.arrangementA, isEnhancedUserInterfaceOn: false)
        )
        #expect(window.frame == to)
    }

    @Test
    func `a restore onto another display sets the position, the size, the position and the size again`() {
        let from = Frame(x: 261, y: 165, width: 1148, height: 645)
        #expect(
            AccessibilityPlan.restore(
                to: Frame(x: 100, y: -900, width: 1500, height: 800), from: from, displays: Trip.arrangementA,
                isEnhancedUserInterfaceOn: true) == [
                    .setEnhancedUserInterface(false),
                    .setPosition(CGPoint(x: 100, y: -900)),
                    .setSize(CGSize(width: 1500, height: 800)),
                    .setPosition(CGPoint(x: 100, y: -900)),
                    .setSize(CGSize(width: 1500, height: 800)),
                    .setEnhancedUserInterface(true),
                ])
    }

    @Test func `a restore within one display keeps the size, position, size order`() {
        #expect(
            AccessibilityPlan.restore(
                to: frame, from: Frame(x: 600, y: 300, width: 400, height: 300), displays: Trip.arrangementA,
                isEnhancedUserInterfaceOn: false) == [
                    .setSize(CGSize(width: 800, height: 500)),
                    .setPosition(CGPoint(x: 40, y: 60)),
                    .setSize(CGSize(width: 800, height: 500)),
                ])
    }

    @Test func `a restore from a frame on no display keeps the size, position, size order`() {
        #expect(
            AccessibilityPlan.restore(
                to: Frame(x: 100, y: -900, width: 1500, height: 800),
                from: Frame(x: 5000, y: 5000, width: 400, height: 300), displays: Trip.arrangementA,
                isEnhancedUserInterfaceOn: false) == [
                    .setSize(CGSize(width: 1500, height: 800)),
                    .setPosition(CGPoint(x: 100, y: -900)),
                    .setSize(CGSize(width: 1500, height: 800)),
                ])
    }

    @Test func `a park turns the flag off, sets the position, then turns the flag back on`() {
        #expect(
            AccessibilityPlan.park(at: CGPoint(x: 1511, y: 981), isEnhancedUserInterfaceOn: true) == [
                .setEnhancedUserInterface(false),
                .setPosition(CGPoint(x: 1511, y: 981)),
                .setEnhancedUserInterface(true),
            ])
    }

    @Test func `a park leaves the flag alone when it was already off`() {
        #expect(
            AccessibilityPlan.park(at: CGPoint(x: 1511, y: 981), isEnhancedUserInterfaceOn: false) == [
                .setPosition(CGPoint(x: 1511, y: 981))
            ])
    }

    @Test func `a focus raises the window, then activates its app`() {
        #expect(AccessibilityPlan.focus(isMinimized: false) == [.raise, .activateApp])
    }

    @Test func `a focus of a minimized window does nothing, since a raise would take it out of the Dock`() {
        #expect(AccessibilityPlan.focus(isMinimized: true) == [])
    }
}

extension AccessibilityPlanTests {
    /// A window restored from one display's frame to another's.
    struct Trip: Sendable, CustomTestStringConvertible {
        let name: String
        let displays: [Frame]
        let from: Frame
        let to: Frame

        var testDescription: String { name }

        /// The MacBook (1470 pt wide) main, the AW2724HF above it.
        static let arrangementA = [
            Frame(x: 0, y: 0, width: 1470, height: 956), Frame(x: -242, y: -1080, width: 1920, height: 1080),
        ]
        /// The AW2724HF main, the MacBook below it, its right edge at 1712.
        static let arrangementB = [
            Frame(x: 0, y: 0, width: 1920, height: 1080), Frame(x: 242, y: 1080, width: 1470, height: 956),
        ]

        /// The frames of daily-workflow-gaps Issue 15, which came back 1370 and 1520 pt wide.
        static let macBookToAW2724HF = [
            Trip(
                name: "arrangement A", displays: arrangementA, from: Frame(x: 261, y: 165, width: 1148, height: 645),
                to: Frame(x: 100, y: -900, width: 1500, height: 800)),
            Trip(
                name: "arrangement B", displays: arrangementB, from: Frame(x: 389, y: 1150, width: 1200, height: 711),
                to: Frame(x: 192, y: 84, width: 1567, height: 803)),
        ]
    }
}

/// A window as macOS treated a Chrome window on the owner's Mac (Issue 15's
/// discovery): a size is cut to the right and bottom edges of the display the
/// window is on, and once a size was cut, a move does not change that display
/// for the rest of the restore.
private struct RecordedWindow {
    private(set) var frame: Frame
    private let displays: [Frame]
    private var display: Frame?
    private var wasCut = false

    init(frame: Frame, displays: [Frame]) {
        self.frame = frame
        self.displays = displays
        display = Self.display(of: frame, among: displays)
    }

    mutating func carryOut(_ steps: [AccessibilityStep]) {
        for step in steps {
            switch step {
            case .setSize(let size):
                let display = display ?? frame
                frame.width = min(size.width, display.rect.maxX - frame.x)
                frame.height = min(size.height, display.rect.maxY - frame.y)
                wasCut = wasCut || frame.width < size.width || frame.height < size.height
            case .setPosition(let point):
                frame.x = point.x
                frame.y = point.y
                if !wasCut { display = Self.display(of: frame, among: displays) }
            case .setEnhancedUserInterface, .raise, .activateApp:
                break
            }
        }
    }

    private static func display(of frame: Frame, among displays: [Frame]) -> Frame? {
        displays.first { $0.rect.contains(frame.center) }
    }
}
