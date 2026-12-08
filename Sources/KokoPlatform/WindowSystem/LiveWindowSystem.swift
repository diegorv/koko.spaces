import AppKit
import CoreGraphics
import Darwin
import KokoCore

/// The window system of the running Mac. Each observation reads the
/// CoreGraphics window list, then every regular app's windows through
/// Accessibility, each app on its own worker thread and within the scan's
/// deadline (`WindowScan`).
@MainActor
package final class LiveWindowSystem: WindowSystem {
    /// One per regular app, kept across observations; an app's worker is
    /// released, which stops its thread, once the app is no longer scanned.
    private var workers: [Int32: AccessibilityWorker] = [:]
    /// Where each scanned app's window notifications go, with the app's pid;
    /// nil while nobody watches.
    private var notificationHandler: (@Sendable (Int32, AccessibilityNotification) -> Void)?
    /// The windows an app posted the destroyed notification for, kept while
    /// CoreGraphics still lists them.
    private var destroyedWindowIDs: Set<UInt32> = []
    /// Where each app's worker writes its refused observer and dropped windows.
    private let eventLog: EventLog
    /// The lines written about each running app, kept across its workers.
    private var reports: [Int32: AppAccessibilityReports] = [:]
    /// The Dock's Accessibility thread, made on the first Dock read and again
    /// once the Dock runs under another pid.
    private var dockWorker: AccessibilityWorker?

    package init(eventLog: EventLog = EventLog(.observing)) {
        self.eventLog = eventLog
    }

    package func observe(displays: [Display], time: Duration) async -> Observation? {
        let running = NSWorkspace.shared.runningApplications
        let ownPID = ProcessInfo.processInfo.processIdentifier
        // koko itself is not read: its windows are never managed, and an
        // Accessibility call into its own process can deadlock.
        let apps = running.filter { $0.activationPolicy == .regular && $0.processIdentifier != ownPID }
        guard let windowList = await WindowListReader.entries() else { return nil }
        destroyedWindowIDs.formIntersection(windowList.map(\.windowID))
        var layers: [Int32: [UInt32: Int]] = [:]
        for entry in windowList {
            layers[entry.pid, default: [:]][entry.windowID] = entry.layer
        }

        let runningPIDs = Set(running.map(\.processIdentifier))
        // A pid that ended may be given to another app later.
        reports = reports.filter { runningPIDs.contains($0.key) }
        var scanned: [Int32: AccessibilityWorker] = [:]
        let reads = apps.map { app -> WindowScan.Read in
            let pid = app.processIdentifier
            let worker = workers[pid] ?? makeWorker(pid: pid)
            scanned[pid] = worker
            let isHidden = app.isHidden
            let appLayers = layers[pid] ?? [:]
            return { try await worker.windowCandidates(isAppHidden: isHidden, layers: appLayers) }
        }
        workers = scanned
        let answers = await WindowScan.answers(to: reads)

        let observedApps = zip(apps, answers).map { app, answer in
            // An app without a bundle id shares the empty one with every other
            // such app. Its windows leave no waiting place when they go, and
            // never fill one.
            ObservedApp(
                bundleID: BundleID(rawValue: app.bundleIdentifier ?? ""), pid: app.processIdentifier,
                processStart: Self.processStart(of: app.processIdentifier), activationPolicy: .regular, isKoko: false,
                answer: answer, name: app.localizedName)
        }
        let answersByPID = Dictionary(zip(apps.map(\.processIdentifier), answers)) { first, _ in first }
        // Read once, so the window is the focused window of the pid reported with it.
        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let frontmost = await focusedWindow(of: frontmostPID, answers: answersByPID)
        return Observation(
            displays: displays, windowList: windowList, apps: observedApps,
            runningPIDs: runningPIDs, frontmostWindow: frontmost,
            frontmostPID: frontmostPID,
            isSessionLocked: Self.isSessionLocked, isLeftMouseDown: NSEvent.pressedMouseButtons & 1 != 0, time: time,
            destroyedWindows: destroyedWindowIDs)
    }

    /// Records that an app posted the destroyed notification for `windowID`,
    /// for the observations to come.
    package func noteDestroyed(_ windowID: UInt32) {
        destroyedWindowIDs.insert(windowID)
    }

    package func dockItemApp(at point: CGPoint) async -> Int32? {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { return nil }
        let worker =
            dockWorker.flatMap { $0.pid == dock.processIdentifier ? $0 : nil }
            ?? AccessibilityWorker(pid: dock.processIdentifier, eventLog: eventLog)
        dockWorker = worker
        guard let url = try? await worker.applicationDockItemURL(at: point) else { return nil }
        let apps = NSWorkspace.shared.runningApplications.filter { $0.bundleURL?.path == url.path }
        return (apps.first { $0.isActive } ?? apps.first)?.processIdentifier
    }

    package func windowIDs() async -> Set<UInt32>? {
        await WindowListReader.entries().map { Set($0.map(\.windowID)) }
    }

    package func onScreenWindowList() async -> [WindowListEntry] {
        await WindowListReader.onScreenEntries()
    }

    package func setPosition(of window: LiveBinding, to position: CGPoint) async throws {
        try await worker(for: window).setPosition(position, ofWindow: window.windowID)
    }

    package func restore(_ window: LiveBinding, to frame: Frame) async throws {
        try await worker(for: window).restore(window: window.windowID, to: frame, displays: Self.displayFrames)
    }

    package func park(_ window: LiveBinding, at position: CGPoint) async throws -> CGPoint? {
        try await worker(for: window).park(window: window.windowID, at: position)
    }

    package func focus(_ window: LiveBinding) async throws {
        try await worker(for: window).focus(window: window.windowID)
    }

    package func activateKoko() async {
        NSApp.activate()
    }

    /// A fresh event's location is in the global top-left space, as the
    /// core's; `NSEvent.mouseLocation` is bottom-left.
    package func pointerLocation() -> CGPoint? {
        CGEvent(source: nil)?.location
    }

    /// After a warp macOS holds back the mouse's own moves for a moment;
    /// re-associating the mouse with the pointer is the workaround GLFW and
    /// SDL use against that stall.
    package func warpPointer(to point: CGPoint) {
        CGWarpMouseCursorPosition(point)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    /// Sends the window notifications of every app scanned from now on, and
    /// of those scanned already, to `handler`, on each app's worker thread.
    package func startWatching(_ handler: @escaping @Sendable (Int32, AccessibilityNotification) -> Void) {
        notificationHandler = handler
        for (pid, worker) in workers {
            worker.startWatching { handler(pid, $0) }
        }
    }

    package func stopWatching() {
        notificationHandler = nil
        for worker in workers.values {
            worker.stopWatching()
        }
    }

    /// The worker of the window's app, made when the app has none yet.
    private func worker(for window: LiveBinding) -> AccessibilityWorker {
        worker(forPID: window.pid)
    }

    /// The worker of the app `pid`, made when the app has none yet.
    private func worker(forPID pid: Int32) -> AccessibilityWorker {
        let worker = workers[pid] ?? makeWorker(pid: pid)
        workers[pid] = worker
        return worker
    }

    private func makeWorker(pid: Int32) -> AccessibilityWorker {
        let appReports = reports[pid] ?? AppAccessibilityReports()
        reports[pid] = appReports
        let worker = AccessibilityWorker(pid: pid, eventLog: eventLog, reports: appReports)
        if let notificationHandler {
            worker.startWatching { notificationHandler(pid, $0) }
        }
        return worker
    }

    /// The focused window of the frontmost app `pid`; nil when there is no
    /// frontmost app, it has none or the read fails, which the core treats
    /// alike. It is read only when that app answered this scan, so the read
    /// never queues behind a hung one on the app's thread. It runs after the
    /// scan, outside its deadline: an app that answered and then stops
    /// answering adds up to the messaging timeout (SW-6) to that observation,
    /// which is accepted over a second deadline for one call. The
    /// CoreGraphics list is not used instead: it is read
    /// with `optionAll`, whose order Apple does not document as front to back.
    private func focusedWindow(of pid: Int32?, answers: [Int32: AppAnswer]) async -> UInt32? {
        guard let pid, case .answered = answers[pid], let worker = workers[pid]
        else { return nil }
        return try? await worker.focusedWindowID()
    }

    private static var isSessionLocked: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    /// The active displays' bounds, in the global space with its origin at
    /// the main display's top-left that window positions use.
    private static var displayFrames: [Frame] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map { Frame(CGDisplayBounds($0)) }
    }

    /// The process start time in seconds since 1970, from the kernel; 0 when
    /// the kernel does not answer (the process has just ended).
    private static func processStart(of pid: Int32) -> Double {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&name, u_int(name.count), &info, &size, nil, 0) == 0, size > 0 else { return 0 }
        let start = info.kp_proc.p_un.__p_starttime
        return Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000
    }
}
