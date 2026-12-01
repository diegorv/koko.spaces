// The frame-match test is ported from Plonk (MIT, Copyright (c) 2026 ostapondo),
// App/Tests/plonkTests/AppRuleTests.swift.
import CoreGraphics
import Foundation
import KokoCore
import KokoPlatform
import Testing

struct WindowListReaderTests {
    /// The window server rounds to whole points, so a window seen through it
    /// and through Accessibility is the same within one point.
    @Test func `the same frame through two APIs is the same window`() {
        let accessibility = Frame(x: 10.4, y: 20, width: 300, height: 200.6)
        #expect(WindowListReader.isSameFrame(accessibility, Frame(x: 10, y: 20, width: 300, height: 201)))
        #expect(!WindowListReader.isSameFrame(accessibility, Frame(x: 12, y: 20, width: 300, height: 200)))
    }

    // CoreGraphics answers with CFNumbers, which reach Swift as NSNumbers.
    @Test func `every listed window of every layer is read, and an entry without bounds is skipped`() {
        let bounds = ["X": 40.0, "Y": 60.0, "Width": 800.0, "Height": 500.0]
        let info: [[String: Any]] = [
            [
                kCGWindowNumber as String: NSNumber(value: 11), kCGWindowOwnerPID as String: NSNumber(value: 501),
                kCGWindowLayer as String: NSNumber(value: 0),
                kCGWindowBounds as String: bounds,
            ],
            [
                kCGWindowNumber as String: NSNumber(value: 12), kCGWindowOwnerPID as String: NSNumber(value: 77),
                kCGWindowLayer as String: NSNumber(value: 25),
                kCGWindowBounds as String: bounds,
            ],
            [
                kCGWindowNumber as String: NSNumber(value: 13), kCGWindowOwnerPID as String: NSNumber(value: 501),
                kCGWindowLayer as String: NSNumber(value: 0),
            ],
        ]

        #expect(
            WindowListReader.entries(from: info) == [
                WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Frame(x: 40, y: 60, width: 800, height: 500)),
                WindowListEntry(windowID: 12, pid: 77, layer: 25, bounds: Frame(x: 40, y: 60, width: 800, height: 500)),
            ])
    }

    /// A nil answer is a failed query, which must not read as a desk with no windows.
    @Test func `no answer from CoreGraphics is no list, and an empty answer is an empty list`() {
        #expect(WindowListReader.entries(fromAnswer: nil) == nil)
        #expect(WindowListReader.entries(fromAnswer: [] as CFArray) == [])
    }

    @Test func `an answer that is a list of windows is read like any list`() {
        let bounds = ["X": 40.0, "Y": 60.0, "Width": 800.0, "Height": 500.0]
        let info: [[String: Any]] = [
            [
                kCGWindowNumber as String: NSNumber(value: 11), kCGWindowOwnerPID as String: NSNumber(value: 501),
                kCGWindowLayer as String: NSNumber(value: 0), kCGWindowBounds as String: bounds,
            ],
            [kCGWindowOwnerPID as String: NSNumber(value: 501), kCGWindowLayer as String: NSNumber(value: 0)],
        ]

        #expect(
            WindowListReader.entries(fromAnswer: info as CFArray) == [
                WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Frame(x: 40, y: 60, width: 800, height: 500))
            ])
    }
}
