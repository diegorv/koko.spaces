import CoreGraphics
import KokoCore

/// Pointer input for the drag tracker (SW-8). A service, so the mouse tap
/// listens only while koko is trusted.
///
/// Window frames come from the CoreGraphics window list, never from
/// Accessibility, so a hung app costs nothing: at mouse-down the list gives
/// the window under the cursor, and during the drag that window's bounds.
/// The one Accessibility read is the Dock's, for the item under a
/// mouse-down while the focused window is one koko does not track; the
/// mouse-up and the drag wait for it.
///
/// macOS also resizes a window from a few points outside its edge, over its
/// neighbour or the desktop, so the window under the cursor may not be the
/// one that moves (story 44). The mouse-down keeps the windows near the
/// cursor (`windowsNearCursor`) with their bounds then; while the grabbed
/// window, if any, keeps its size, the first of them whose size changes
/// becomes the grabbed window, once per drag, and the core is sent a new
/// `.down` for it, with the mouse-down's location and bounds, so its drag
/// starts at the mouse-down. A move changes no size, so it never switches.
///
/// ⇧ comes from the combined session state, read on a 30 Hz timer from the
/// first drag after a mouse-down until mouse-up, because a keyboard tap may
/// trigger the Input Monitoring prompt.
@MainActor
package final class PointerService: Service {
    /// How often ⇧ is read while a drag moves.
    package static let flagsInterval: Duration = .seconds(1) / 30

    private enum Input {
        case mouse(MouseEvent)
        case shift(isDown: Bool)
    }

    /// Gets every pointer event, in the order the mouse tap and the flags
    /// timer produced them.
    package var onPointer: (@MainActor (PointerEvent) -> Void)?
    /// Called once per mouse-up, after its pointer event, with the pid of
    /// the app whose Dock item the mouse-down was on (`asksDock`), else nil.
    package var onMouseUp: (@MainActor (Int32?) -> Void)?
    /// Whether a mouse-down asks the Dock which app's item is under it: only
    /// while the focused window is one koko does not track, so most clicks
    /// cost no Accessibility call.
    package var asksDock: @MainActor () -> Bool = { false }
    /// koko's own windows a mouse-down never grabs: the focus border, which
    /// sits at layer 0 directly below the window it outlines.
    package var skippedWindows: @MainActor () -> Set<UInt32> = { [] }
    /// The handling of the last input queued. Each waits for the one before
    /// it, so the core sees the inputs in order (SW-7); `stop()` turns the
    /// ones still waiting into no-ops.
    package private(set) var handling: Task<Void, Never>?

    private let mouseTap: any MouseTap
    private let windowSystem: any WindowSystem
    private let scheduler: any Scheduler
    private let isShiftDown: @MainActor () -> Bool
    /// Where the `pointer` lines go; the default writes the unified log only.
    private let eventLog: EventLog
    /// Bumped by `stop()`, so an input queued before it is dropped.
    private var session = 0
    /// Mouse events queued and not yet handled. A drag with a newer mouse
    /// event behind it is skipped: that one carries a newer location.
    private var queuedMouseEvents = 0
    private var isButtonDown = false
    /// The flags timer's next read; nil while it is stopped.
    private var flagsTimer: (any ScheduledCall)?
    /// The last ⇧ reading sent, or up at the start of a drag: a grab starts with ⇧ up.
    private var lastShift = false
    /// The window the mouse-down grabbed, with its bounds as last read.
    private var grabbed: WindowListEntry?
    /// The grabbed window's bounds at mouse-down, which tell whether it is the one being resized.
    private var grabbedStartFrame: Frame?
    /// Where the button went down.
    private var downLocation = CGPoint.zero
    /// The windows, at any layer, under the cursor at mouse-down.
    private var windowsUnderDown: Set<UInt32> = []
    /// The windows near the cursor at mouse-down, with their bounds then;
    /// empty once the grab has switched to one of them, or the button is up.
    private var candidates: [WindowListEntry] = []
    /// The app whose Dock item the mouse-down was on, until mouse-up.
    private var dockItemApp: Int32?
    /// The last ⇧ reading sent to the core since the mouse-down: a switched
    /// grab starts with ⇧ up in the core, so it is sent again when down.
    private var shiftSent = false

    /// - Parameter isShiftDown: reads ⇧ from the combined session state.
    package init(
        mouseTap: any MouseTap, windowSystem: any WindowSystem, scheduler: any Scheduler,
        isShiftDown: @escaping @MainActor () -> Bool, eventLog: EventLog = EventLog(.pointer)
    ) {
        self.mouseTap = mouseTap
        self.windowSystem = windowSystem
        self.scheduler = scheduler
        self.isShiftDown = isShiftDown
        self.eventLog = eventLog
    }

    /// Sends the pointer events to the Engine and asks it for an observation
    /// on each mouse-up, which is when the joins deferred during a drag
    /// happen. A click on an app's Dock item also asks for that app's
    /// activation after the scan: when the app is already in front (after a
    /// click in Meet's picture in picture), macOS reports no activation and
    /// no focus change for it. The Engine owns this service, so both are
    /// held weakly (SW-37).
    package func connect(to engine: Engine) {
        onPointer = { [weak engine] in engine?.send(.pointer($0)) }
        onMouseUp = { [weak engine] dockItemApp in
            if let dockItemApp {
                engine?.requestScan(thenActivateIfFrontmost: dockItemApp)
            } else {
                engine?.requestScan()
            }
        }
        asksDock = { [weak engine] in engine?.state.focusedWindow == nil }
    }

    package func start() {
        do {
            try mouseTap.start { [weak self] in self?.received($0) }
        } catch {
            eventLog.log(level: .error, "The mouse tap did not start; drags show no zones")
        }
    }

    package func stop() {
        mouseTap.stop()
        stopReadingFlags()
        session += 1
        queuedMouseEvents = 0
        isButtonDown = false
        grabbed = nil
        candidates = []
        dockItemApp = nil
    }

    /// Runs in the tap's callback, so it only starts or stops the flags
    /// timer and queues the event (SW-8).
    private func received(_ event: MouseEvent) {
        switch event {
        case .down:
            isButtonDown = true
            stopReadingFlags()
        case .dragged:
            if isButtonDown, flagsTimer == nil {
                lastShift = false
                readFlags()
            }
        case .up:
            isButtonDown = false
            stopReadingFlags()
        }
        queuedMouseEvents += 1
        enqueue(.mouse(event))
    }

    /// Reads ⇧ now and again every `flagsInterval`; a reading that differs
    /// from the last one is queued as one pointer event.
    private func readFlags() {
        let isDown = isShiftDown()
        if isDown != lastShift {
            lastShift = isDown
            enqueue(.shift(isDown: isDown))
        }
        flagsTimer = scheduler.schedule(after: Self.flagsInterval) { [weak self] in
            self?.readFlags()
        }
    }

    private func stopReadingFlags() {
        flagsTimer?.cancel()
        flagsTimer = nil
    }

    private func enqueue(_ input: Input) {
        let previous = handling
        let session = session
        handling = Task { [weak self] in
            await previous?.value
            await self?.handle(input, in: session)
        }
    }

    private func handle(_ input: Input, in session: Int) async {
        guard session == self.session else { return }
        switch input {
        case .shift(let isDown):
            shiftSent = isDown
            onPointer?(.shiftChanged(isShiftDown: isDown))
        case .mouse(let event):
            queuedMouseEvents -= 1
            await handle(event, in: session)
        }
    }

    private func handle(_ event: MouseEvent, in session: Int) async {
        switch event {
        case .down(let location):
            let windowList = await windowSystem.onScreenWindowList()
            guard session == self.session else { return }
            let skipped = skippedWindows()
            grabbed = windowUnderCursor(location, in: windowList, skipping: skipped)
            grabbedStartFrame = grabbed?.bounds
            downLocation = location
            candidates = windowsNearCursor(location, in: windowList, skipping: skipped)
            shiftSent = false
            windowsUnderDown = Set(windowList.filter { $0.bounds.rect.contains(location) }.map(\.windowID))
            onPointer?(.down(location: location, window: grabbed, windowsUnderCursor: windowsUnderDown))
            let dockApp = asksDock() ? await windowSystem.dockItemApp(at: location) : nil
            guard session == self.session else { return }
            dockItemApp = dockApp
        case .dragged(let location):
            guard queuedMouseEvents == 0, let frame = await grabbedFrame(in: session) else { return }
            onPointer?(.dragged(location: location, frame: frame))
        case .up(let location):
            let frame = await grabbedFrame(in: session)
            guard session == self.session else { return }
            if let frame { onPointer?(.up(location: location, frame: frame)) }
            grabbed = nil
            candidates = []
            onMouseUp?(dockItemApp)
            dockItemApp = nil
        }
    }

    /// The grabbed window's bounds in the window list now, or as last read
    /// when it is no longer listed, after switching the grab to a window
    /// near the cursor that is being resized; nil when nothing is grabbed
    /// or the service stopped meanwhile.
    private func grabbedFrame(in session: Int) async -> Frame? {
        guard grabbed != nil || !candidates.isEmpty else { return nil }
        let windowList = await windowSystem.onScreenWindowList()
        guard session == self.session else { return nil }
        if let window = grabbed, let entry = windowList.first(where: { Self.isSameWindow($0, as: window) }) {
            grabbed = entry
        }
        switchToResizedCandidate(in: windowList)
        return grabbed?.bounds
    }

    /// While the grabbed window, if any, keeps its mouse-down size, makes
    /// the first candidate whose size has changed the grabbed window and
    /// sends the core its mouse-down, with ⇧ again when it is held.
    private func switchToResizedCandidate(in windowList: [WindowListEntry]) {
        guard !candidates.isEmpty else { return }
        if let grabbed, let start = grabbedStartFrame, Self.isResized(grabbed.bounds, from: start) { return }
        for candidate in candidates {
            guard let entry = windowList.first(where: { Self.isSameWindow($0, as: candidate) }),
                Self.isResized(entry.bounds, from: candidate.bounds)
            else { continue }
            grabbed = entry
            grabbedStartFrame = candidate.bounds
            candidates = []
            onPointer?(.down(location: downLocation, window: candidate, windowsUnderCursor: windowsUnderDown))
            if shiftSent { onPointer?(.shiftChanged(isShiftDown: true)) }
            return
        }
    }

    private static func isResized(_ frame: Frame, from start: Frame) -> Bool {
        let tolerance = DragTuning.standard.sizeTolerance
        return abs(frame.width - start.width) > tolerance || abs(frame.height - start.height) > tolerance
    }

    private static func isSameWindow(_ entry: WindowListEntry, as other: WindowListEntry) -> Bool {
        entry.windowID == other.windowID && entry.pid == other.pid
    }
}
