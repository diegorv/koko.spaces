import CoreGraphics
import KokoCore
import Testing

struct ParkingGeometryTests {
    private static let terminal = BundleID(rawValue: "com.apple.Terminal")
    private static let zoom = BundleID(rawValue: "us.zoom.xos")
    private static let laptopVisible = Frame(x: 0, y: 33, width: 1512, height: 949)
    private static let monitorFrame = Frame(x: -2560, y: 0, width: 2560, height: 1440)
    private static let monitorVisible = Frame(x: -2560, y: 25, width: 2560, height: 1415)
    /// The laptop's visible frame with a 72-point Dock on its right, and on its left.
    private static let dockRightVisible = Frame(x: 0, y: 33, width: 1440, height: 949)
    private static let dockLeftVisible = Frame(x: 72, y: 33, width: 1440, height: 949)

    struct ParkPointRow: Sendable, CustomTestStringConvertible {
        let testDescription: String
        var frame: Frame = laptop
        let visible: Frame
        let corner: ParkingCorner
        let app: BundleID
        var width: Double = 600
        let expected: CGPoint
    }

    @Test(arguments: [
        ParkPointRow(
            testDescription: "bottom-right", visible: laptopVisible, corner: .bottomRight, app: terminal,
            expected: CGPoint(x: 1511, y: 981)),
        ParkPointRow(
            testDescription: "bottom-right, Zoom", visible: laptopVisible, corner: .bottomRight, app: zoom,
            expected: CGPoint(x: 1512, y: 982)),
        ParkPointRow(
            testDescription: "bottom-right, monitor", frame: monitorFrame,
            visible: monitorVisible, corner: .bottomRight, app: terminal,
            expected: CGPoint(x: -1, y: 1439)),
        ParkPointRow(
            testDescription: "bottom-right, monitor, Zoom", frame: monitorFrame,
            visible: monitorVisible, corner: .bottomRight, app: zoom,
            expected: CGPoint(x: 0, y: 1440)),
        ParkPointRow(
            testDescription: "bottom-left", visible: laptopVisible, corner: .bottomLeft, app: terminal,
            expected: CGPoint(x: -599, y: 981)),
        ParkPointRow(
            testDescription: "bottom-left, Zoom", visible: laptopVisible, corner: .bottomLeft, app: zoom,
            expected: CGPoint(x: -600, y: 982)),
        ParkPointRow(
            testDescription: "bottom-left, monitor, 800 wide", frame: monitorFrame,
            visible: monitorVisible, corner: .bottomLeft,
            app: terminal, width: 800, expected: CGPoint(x: -3359, y: 1439)),
        ParkPointRow(
            testDescription: "top-right", visible: laptopVisible, corner: .topRight, app: terminal,
            expected: CGPoint(x: 1511, y: 33)),
        ParkPointRow(
            testDescription: "top-right, Zoom", visible: laptopVisible, corner: .topRight, app: zoom,
            expected: CGPoint(x: 1512, y: 33)),
        ParkPointRow(
            testDescription: "top-right, monitor", frame: monitorFrame,
            visible: monitorVisible, corner: .topRight, app: terminal,
            expected: CGPoint(x: -1, y: 25)),
        ParkPointRow(
            testDescription: "top-left", visible: laptopVisible, corner: .topLeft, app: terminal,
            expected: CGPoint(x: -599, y: 33)),
        ParkPointRow(
            testDescription: "top-left, Zoom", visible: laptopVisible, corner: .topLeft, app: zoom,
            expected: CGPoint(x: -600, y: 33)),
        ParkPointRow(
            testDescription: "top-left, monitor, 800 wide", frame: monitorFrame,
            visible: monitorVisible, corner: .topLeft, app: terminal,
            width: 800, expected: CGPoint(x: -3359, y: 25)),
        ParkPointRow(
            testDescription: "bottom-right, Dock on the right", visible: dockRightVisible, corner: .bottomRight,
            app: terminal, expected: CGPoint(x: 1439, y: 981)),
        ParkPointRow(
            testDescription: "top-right, Dock on the right", visible: dockRightVisible, corner: .topRight,
            app: terminal, expected: CGPoint(x: 1511, y: 33)),
        ParkPointRow(
            testDescription: "top-right, Dock on the right, Zoom", visible: dockRightVisible, corner: .topRight,
            app: zoom, expected: CGPoint(x: 1512, y: 33)),
        ParkPointRow(
            testDescription: "top-left, Dock on the left", visible: dockLeftVisible, corner: .topLeft, app: terminal,
            expected: CGPoint(x: -599, y: 33)),
    ])
    func
        `the park point leaves a one-point sliver inside the corner's side edge, of the display at a top corner, and Zoom gets no offset`(
            row: ParkPointRow
        )
    {
        #expect(
            ParkingGeometry.parkPoint(
                in: row.visible, of: row.frame, corner: row.corner, app: row.app, width: row.width)
                == row.expected)
    }

    private static let laptop = Frame(x: 0, y: 0, width: 1512, height: 982)
    private static let monitor = Frame(x: 0, y: 0, width: 2560, height: 1440)

    /// The display `main` windows park on with the other displays `others`,
    /// as `scripts/smoke/parking.py` arranges them or as the owner's
    /// arrangements A and B place them, and a parked window `windowHeight`
    /// tall that `shows` on another display or not.
    struct CornerRow: Sendable, CustomTestStringConvertible {
        let testDescription: String
        var main: Frame = laptop
        var visible: Frame = laptopVisible
        let others: [Frame]
        let expected: ParkingCorner
        var windowHeight: Double = 600
        var shows = false
    }

    @Test(arguments: [
        CornerRow(testDescription: "one display", others: [], expected: .bottomRight),
        CornerRow(
            testDescription: "right, tops aligned", others: [Frame(x: 1512, y: 0, width: 2560, height: 1440)],
            expected: .bottomLeft),
        CornerRow(
            testDescription: "right, bottoms aligned", others: [Frame(x: 1512, y: -458, width: 2560, height: 1440)],
            expected: .bottomLeft),
        CornerRow(
            testDescription: "below, left edges aligned", others: [Frame(x: 0, y: 982, width: 2560, height: 1440)],
            expected: .bottomLeft),
        CornerRow(
            testDescription: "below, centred", others: [Frame(x: -524, y: 982, width: 2560, height: 1440)],
            expected: .topRight),
        CornerRow(
            testDescription: "left", others: [Frame(x: -2560, y: 0, width: 2560, height: 1440)],
            expected: .bottomRight),
        CornerRow(
            testDescription: "above, centred", others: [Frame(x: -524, y: -1440, width: 2560, height: 1440)],
            expected: .bottomRight),
        CornerRow(
            testDescription: "diagonally below-right", others: [Frame(x: 1512, y: 982, width: 2560, height: 1440)],
            expected: .bottomLeft),
        CornerRow(
            testDescription: "the monitor main, the laptop to its right", main: monitor,
            visible: Frame(x: 0, y: 25, width: 2560, height: 1415),
            others: [Frame(x: 2560, y: 0, width: 1512, height: 982)], expected: .bottomLeft),
        CornerRow(
            testDescription: "the monitor main, the laptop below it, centred", main: monitor,
            visible: Frame(x: 0, y: 25, width: 2560, height: 1415),
            others: [Frame(x: 524, y: 1440, width: 1512, height: 982)], expected: .bottomRight),
        CornerRow(
            testDescription: "the AW2724HF in arrangement A, above the MacBook", main: Fixtures.arrangementA[1].frame,
            visible: Fixtures.arrangementA[1].visibleFrame, others: [Fixtures.arrangementA[0].frame],
            expected: .bottomRight),
        CornerRow(
            testDescription: "the AW2724HF in arrangement B, main, the MacBook below it",
            main: Fixtures.arrangementB[0].frame, visible: Fixtures.arrangementB[0].visibleFrame,
            others: [Fixtures.arrangementB[1].frame], expected: .bottomRight),
        CornerRow(
            testDescription: "right and below, centred",
            others: [
                Frame(x: 1512, y: 0, width: 1000, height: 982), Frame(x: -524, y: 982, width: 2560, height: 1440),
            ],
            expected: .topLeft),
        // The limit of a top corner (ADR-0003): a window taller than the
        // main display below the visible frame's top reaches the display below.
        CornerRow(
            testDescription: "below, centred, a window taller than the main visible frame",
            others: [Frame(x: -524, y: 982, width: 2560, height: 1440)], expected: .topRight, windowHeight: 1000,
            shows: true),
    ])
    func `the corner is the first of bottom-right, bottom-left, top-right, top-left with no neighbour within reach`(
        row: CornerRow
    ) {
        let corner = ParkingGeometry.corner(for: row.main, among: [row.main] + row.others)
        #expect(corner == row.expected)
        // A parked window 800 wide, at its park point or as far above it as
        // macOS has been seen to leave a bottom park (51 pt, hardening Issue
        // 07), shows no more than the 2 pt `smoke.sh parking` tolerates on
        // any other display, unless the row `shows`.
        let point = ParkingGeometry.parkPoint(
            in: row.visible, of: row.main, corner: corner, app: Self.terminal, width: 800)
        for lift in row.shows ? [0.0] : [0.0, 51] {
            let parked = CGRect(x: point.x, y: point.y - lift, width: 800, height: row.windowHeight)
            let isShown = row.others.contains { other in
                let shows = parked.intersection(other.rect)
                return !shows.isNull && shows.width > 2 && shows.height > 2
            }
            #expect(isShown == row.shows, "\(lift) pt up")
        }
    }

    @Test func `with a neighbour beside both side edges no corner is clear, and the corner stays bottom-right`() {
        let others = [
            Frame(x: 1512, y: 0, width: 2560, height: 1440), Frame(x: -2560, y: 0, width: 2560, height: 1440),
        ]
        #expect(ParkingGeometry.corner(for: Self.laptop, among: [Self.laptop] + others) == .bottomRight)
    }
}
