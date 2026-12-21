import ApplicationServices
import CoreGraphics
import Foundation
import KokoCore
import KokoPlatform
import Testing

/// Where a failed move or focus broke, as the `effect not carried out` line names it.
struct AccessibilityFailureTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-ax-failure-\(UUID().uuidString)", directoryHint: .isDirectory)

    private let plan: [AccessibilityStep] = [
        .setEnhancedUserInterface(false), .setSize(CGSize(width: 800, height: 600)),
        .setPosition(CGPoint(x: 10, y: 20)), .setEnhancedUserInterface(true),
    ]

    @Test func `every step runs even after one fails, and the first failure is thrown at its step`() {
        var run: [AccessibilityStep] = []
        #expect(
            throws: AccessibilityFailure(
                point: .step(.setSize(CGSize(width: 800, height: 600))), error: .cannotComplete)
        ) {
            try AccessibilityFailure.perform(plan) { (step: AccessibilityStep) throws(AccessibilityError) in
                run.append(step)
                switch step {
                case .setSize: throw .cannotComplete
                case .setPosition: throw .failed(code: AXError.failure.rawValue)
                default: break
                }
            }
        }
        #expect(run == plan)
    }

    @Test func `a failed enhanced-UI step throws nothing, since the window still moves`() throws {
        // Chrome reads the flag as on but answers -25208 to setting it.
        var run: [AccessibilityStep] = []
        try AccessibilityFailure.perform(plan) { (step: AccessibilityStep) throws(AccessibilityError) in
            run.append(step)
            if case .setEnhancedUserInterface = step { throw .failed(code: AXError.notImplemented.rawValue) }
        }
        #expect(run == plan)
    }

    @Test func `a failed move step is thrown even after a failed enhanced-UI step`() {
        let position = CGPoint(x: 10, y: 20)
        #expect(throws: AccessibilityFailure(point: .step(.setPosition(position)), error: .cannotComplete)) {
            try AccessibilityFailure.perform(plan) { (step: AccessibilityStep) throws(AccessibilityError) in
                switch step {
                case .setEnhancedUserInterface: throw .failed(code: AXError.notImplemented.rawValue)
                case .setPosition: throw .cannotComplete
                default: break
                }
            }
        }
    }

    @Test func `steps that all succeed throw nothing`() throws {
        var run: [AccessibilityStep] = []
        try AccessibilityFailure.perform(plan) { (step: AccessibilityStep) throws(AccessibilityError) in
            run.append(step)
        }
        #expect(run == plan)
    }

    @Test func `a failed read names its point and keeps the app's error`() {
        #expect(throws: AccessibilityFailure(point: .minimizedRead, error: .cannotComplete)) {
            try AccessibilityFailure.at(.minimizedRead) { () throws(AccessibilityError) -> Bool in
                throw .cannotComplete
            }
        }
    }

    @Test(arguments: [
        (AccessibilityFailure.Point.enhancedUserInterfaceRead, "at enhanced UI read"),
        (.windowLookup, "at window lookup"),
        (.notListed(windowCount: 3), "not listed by pid, 3 windows"),
        (.minimizedRead, "at minimized read"),
        (.step(.setEnhancedUserInterface(false)), "at step set enhanced UI off"),
        (.step(.setEnhancedUserInterface(true)), "at step set enhanced UI on"),
        (.step(.setSize(CGSize(width: 800, height: 600))), "at step set size"),
        (.step(.setPosition(CGPoint(x: 10, y: 20))), "at step set position"),
        (.step(.raise), "at step raise"),
        (.step(.activateApp), "at step activate app"),
    ])
    func `each failure point has its text`(point: AccessibilityFailure.Point, text: String) {
        #expect(point.text == text)
    }

    @Test func `the effect line names the failure point and logs the app's error type and code`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = EventLogFile(folder: folder)
        let effects = EventLog(.effects, file: file)

        effects.logEffectNotCarriedOut(
            "restore of window 7 (com.apple.calculator)",
            AccessibilityFailure(point: .windowLookup, error: .failed(code: -25202)))
        effects.logEffectNotCarriedOut(
            "focus of window 7 (com.apple.calculator)",
            AccessibilityFailure(point: .notListed(windowCount: 3), error: .failed(code: -25202)))
        effects.logEffectNotCarriedOut("park of window 7 (com.apple.calculator)", CancellationError())

        await file.finish()
        let records = EventLogRecord.records(in: try EventLogFile.read(folder: folder) ?? Data())
        #expect(
            records.prefix(2).map(\.text) == [
                "effect not carried out: restore of window 7 (com.apple.calculator) at window lookup: AccessibilityError -25202",
                "effect not carried out: focus of window 7 (com.apple.calculator) not listed by pid, 3 windows: AccessibilityError -25202",
            ])
        // Any other error names no point.
        #expect(
            records.last?.text.hasPrefix(
                "effect not carried out: park of window 7 (com.apple.calculator): CancellationError ")
                == true)
        #expect(records.map(\.category) == [.effects, .effects, .effects])
        #expect(records.map(\.level) == [.error, .error, .error])
        #expect(records.first?.privatePart == String(describing: AccessibilityError.failed(code: -25202)))
    }
}
