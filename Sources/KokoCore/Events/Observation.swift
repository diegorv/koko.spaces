/// A snapshot of what macOS shows right now, taken by the platform and handed
/// to the core as part of an event.
package struct Observation: Equatable, Sendable {
    package var displays: [Display]
    /// Every on-screen and off-screen window CoreGraphics lists, of every app.
    package var windowList: [WindowListEntry]
    /// Each running app's Accessibility answer.
    package var apps: [ObservedApp]
    package var runningPIDs: Set<Int32>
    /// The CoreGraphics window id of the frontmost window, nil when there is none.
    package var frontmostWindow: UInt32?
    /// The pid of the frontmost app, whose focused window `frontmostWindow`
    /// is; nil when no app is frontmost.
    package var frontmostPID: Int32?
    package var isSessionLocked: Bool
    package var isLeftMouseDown: Bool
    /// Monotonic time passed in by the Engine, so the core reads no clock (SW-43).
    package var time: Duration
    /// The windows koko is still moving, filled in by the Engine: a restore
    /// or park is under way or waiting, or landed no earlier than `time`. The
    /// observation may have read them before that move put them in place.
    package var windowsBeingMoved: Set<WindowKey>
    /// The CoreGraphics ids of windows whose app posted Accessibility's
    /// destroyed notification for them, while CoreGraphics still lists them:
    /// Chrome's last window, once closed, keeps its id.
    package var destroyedWindows: Set<UInt32>

    package init(
        displays: [Display], windowList: [WindowListEntry] = [], apps: [ObservedApp] = [],
        runningPIDs: Set<Int32> = [], frontmostWindow: UInt32? = nil, frontmostPID: Int32? = nil,
        isSessionLocked: Bool = false, isLeftMouseDown: Bool = false, time: Duration = .zero,
        windowsBeingMoved: Set<WindowKey> = [], destroyedWindows: Set<UInt32> = []
    ) {
        self.displays = displays
        self.windowList = windowList
        self.apps = apps
        self.runningPIDs = runningPIDs
        self.frontmostWindow = frontmostWindow
        self.frontmostPID = frontmostPID
        self.isSessionLocked = isSessionLocked
        self.isLeftMouseDown = isLeftMouseDown
        self.time = time
        self.windowsBeingMoved = windowsBeingMoved
        self.destroyedWindows = destroyedWindows
    }
}
