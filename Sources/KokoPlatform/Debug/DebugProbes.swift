import CoreGraphics
import KokoCore

/// The Debug submenu's platform probes, for the platform check: each one
/// exercises the hotkey wrapper, the mouse tap or the position write that the
/// services build on, and reports on the HUD. A probe runs only while koko is
/// trusted, and one already running is not started again. The probes live as
/// long as the app.
@MainActor
package final class DebugProbes {
    /// How long the hotkey and mouse probes run before they end by themselves.
    package nonisolated static let duration: Duration = .seconds(10)
    /// How far, in points, the move probe moves the window to the right.
    package nonisolated static let moveDistance: Double = 20
    /// The hotkeys the hotkey probe registers, with the names the HUD shows.
    static let hotkeys: [(hotkey: Hotkey, name: String)] = [
        (.controlOptionCommand1, "⌃⌥⌘1"), (.escape, "Esc"),
    ]

    /// Trust, the state, the window system, the HUD and the clock come from it.
    package let engine: Engine
    private let hotkeyRegistry: any HotkeyRegistry
    private let mouseTap: any MouseTap
    private let isShiftDown: @MainActor () -> Bool
    /// The hotkey probe's registrations and its end, while it runs.
    private var hotkeyRun: (registrations: [any HotkeyRegistration], end: any ScheduledCall)?
    /// The mouse probe's end, while it runs.
    private var mouseEnd: (any ScheduledCall)?
    private var mouseCounts = MouseProbeCounts()
    /// The move probe while it runs. It is never cancelled: it ends on its own
    /// after two writes, and the probes live as long as the app (SW-11).
    package private(set) var moving: Task<Void, Never>?

    /// - Parameter isShiftDown: reads ⇧ from the combined session state, never
    ///   from a keyboard tap, which could trigger the Input Monitoring prompt.
    package init(
        engine: Engine, hotkeys: any HotkeyRegistry, mouseTap: any MouseTap,
        isShiftDown: @escaping @MainActor () -> Bool
    ) {
        self.engine = engine
        hotkeyRegistry = hotkeys
        self.mouseTap = mouseTap
        self.isShiftDown = isShiftDown
    }

    private var isTrusted: Bool { engine.trust == .trusted }

    /// Registers ⌃⌥⌘1 and bare Esc for `duration`; each press shows its name,
    /// and a refused registration shows its status code.
    package func registerHotkeys() {
        guard isTrusted, hotkeyRun == nil else { return }
        var registrations: [any HotkeyRegistration] = []
        for (hotkey, name) in Self.hotkeys {
            do throws(HotkeyError) {
                registrations.append(
                    try hotkeyRegistry.register(hotkey) { [weak self] in
                        self?.engine.hud.announce(ProbeText.pressed(name))
                    })
            } catch {
                switch error {
                case .registrationFailed(let status):
                    engine.hud.announce(ProbeText.notRegistered(name, status: status))
                }
            }
        }
        let end = engine.scheduler.schedule(after: Self.duration) { [weak self] in
            guard let self, let run = hotkeyRun else { return }
            hotkeyRun = nil
            for registration in run.registrations { registration.unregister() }
        }
        hotkeyRun = (registrations, end)
    }

    /// Listens to the mouse for `duration`, then shows the downs, the drags
    /// and whether ⇧ was down during a drag.
    package func listenToTheMouse() {
        guard isTrusted, mouseEnd == nil else { return }
        mouseCounts = MouseProbeCounts()
        do {
            try mouseTap.start { [weak self] event in
                guard let self else { return }
                mouseCounts.count(event, isShiftDown: isShiftDown)
            }
        } catch {
            engine.hud.announce(ProbeText.mouseTapNotCreated)
            return
        }
        mouseEnd = engine.scheduler.schedule(after: Self.duration) { [weak self] in
            guard let self else { return }
            mouseEnd = nil
            mouseTap.stop()
            engine.hud.announce(ProbeText.mouse(mouseCounts))
        }
    }

    /// Moves the frontmost tracked window `moveDistance` to the right and
    /// back: exactly two position writes, unless the first one is refused.
    package func moveTheFrontWindow() {
        guard isTrusted, moving == nil else { return }
        moving = Task {
            await moveFrontWindow()
            moving = nil
        }
    }

    private func moveFrontWindow() async {
        let state = engine.state
        // A fresh observation: the frame the state last saw may be stale.
        guard let observation = await engine.windowSystem.observe(displays: state.displays, time: engine.scheduler.now)
        else {
            engine.hud.announce(ProbeText.windowListUnavailable)
            return
        }
        guard let windowID = observation.frontmostWindow,
            let window = state.windows.values.first(where: { $0.binding.windowID == windowID }),
            let entry = observation.windowList.first(where: {
                $0.windowID == windowID && $0.pid == window.binding.pid
            })
        else {
            engine.hud.announce(ProbeText.noFrontWindow)
            return
        }
        let origin = CGPoint(x: entry.bounds.x, y: entry.bounds.y)
        do {
            try await engine.windowSystem.setPosition(
                of: window.binding, to: CGPoint(x: origin.x + Self.moveDistance, y: origin.y))
            try await engine.windowSystem.setPosition(of: window.binding, to: origin)
            engine.hud.announce(ProbeText.moved(windowID: windowID))
        } catch let failure as AccessibilityFailure {
            engine.hud.announce(ProbeText.moveFailed(failure.error))
        } catch {
            // The worker throws nothing else but `CancellationError`, and this
            // task is never cancelled.
        }
    }
}
