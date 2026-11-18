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

    package init() {}

    package func observe(displays: [Display], time: Duration) async -> Observation {
        let running = NSWorkspace.shared.runningApplications
        let ownPID = ProcessInfo.processInfo.processIdentifier
        // koko itself is not read: its windows are never managed, and an
        // Accessibility call into its own process can deadlock.
        let apps = running.filter { $0.activationPolicy == .regular && $0.processIdentifier != ownPID }
        let windowList = await WindowListReader.entries()
        var layers: [Int32: [UInt32: Int]] = [:]
        for entry in windowList {
            layers[entry.pid, default: [:]][entry.windowID] = entry.layer
        }

        var scanned: [Int32: AccessibilityWorker] = [:]
        let reads = apps.map { app -> WindowScan.Read in
            let pid = app.processIdentifier
            let worker = workers[pid] ?? AccessibilityWorker(pid: pid)
            scanned[pid] = worker
            let isHidden = app.isHidden
            let appLayers = layers[pid] ?? [:]
            return { try await worker.windowCandidates(isAppHidden: isHidden, layers: appLayers) }
        }
        workers = scanned
        let answers = await WindowScan.answers(to: reads)

        let observedApps = zip(apps, answers).map { app, answer in
            // An app without a bundle id shares the empty one with every other
            // such app; accepted while the bundle id only fills fingerprints,
            // which nothing matches on until MVP 02.
            ObservedApp(
                bundleID: BundleID(rawValue: app.bundleIdentifier ?? ""), pid: app.processIdentifier,
                processStart: Self.processStart(of: app.processIdentifier), activationPolicy: .regular, isKoko: false,
                answer: answer)
        }
        // The frontmost window is not read yet and stays nil: whatever needs
        // it first (the "Move the front window" probe) reads it.
        return Observation(
            displays: displays, windowList: windowList, apps: observedApps,
            runningPIDs: Set(running.map(\.processIdentifier)), isSessionLocked: Self.isSessionLocked,
            isLeftMouseDown: NSEvent.pressedMouseButtons & 1 != 0, time: time)
    }

    private static var isSessionLocked: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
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
