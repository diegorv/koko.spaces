import KokoCore

extension Engine {
    /// A workspace activation captured when the notification reaches the main actor.
    package struct AppActivationNotice: Sendable {
        let pid: Int32
        let order: Int
        let possibleFeedback: Bool
        let completedFocusCount: Int
    }

    /// Take the order and consume any expected native feedback before the trigger is queued.
    package func appActivationReceived(pid: Int32) -> AppActivationNotice {
        foregroundOrder += 1
        latestAppActivationOrder = foregroundOrder
        return AppActivationNotice(
            pid: pid, order: foregroundOrder, possibleFeedback: effectDispatcher.consumeFocusFeedback(from: pid),
            completedFocusCount: effectDispatcher.completedFocusCount)
    }

    /// Request the scan that can corroborate this workspace notification.
    package func requestScan(after notice: AppActivationNotice) {
        activationNoticeAfterScan = notice
        requestScan(thenActivate: notice.pid)
    }

    /// An AX-only request may have replaced the scan. Use the original workspace
    /// notification and the PID and window actually observed by the surviving scan.
    func acceptForeground(_ notice: AppActivationNotice, from observation: Observation, scanAskedAt: Int?) {
        guard trust == .trusted, !observation.isSessionLocked, notice.order == latestAppActivationOrder,
            observation.frontmostPID == notice.pid
        else { return }
        effectDispatcher.confirmForeground(of: notice.pid, afterCompletedFocus: notice.completedFocusCount)
        guard !notice.possibleFeedback, notice.order == foregroundOrder, notice.pid != pid,
            let id = observation.frontmostWindow,
            !isReadBeforeKokoParked(.activated(pid: notice.pid, focusedWindow: id), scanAskedAt: scanAskedAt),
            let window = state.windows.values.first(where: {
                $0.binding.pid == notice.pid && $0.binding.windowID == id
            }),
            case .shown = window.visibility
        else { return }
        effectDispatcher.discardPendingFocus(except: window.key)
    }

    /// How long after koko focuses a window that window's app may still
    /// report that focus. A tuning value: on the real Mac the reports came
    /// up to about 0.5 s after the focus.
    package static let ownFocusReportTime = Duration.seconds(1)

    /// How often the window-id check runs. A tuning value: the spec asks for
    /// about every 2 s.
    package static let windowListCheckInterval = Duration.seconds(2)

    /// Takes a fresh observation and sends it as `observed`. A scan still in
    /// flight is cancelled and never reaches the core, so only the newer
    /// observation does, even when the older one finishes last.
    ///
    /// With `pid`, an `activated` follows the observation, from whichever
    /// scan sends one next: for the app frontmost at that scan and its
    /// focused window, else for `pid` with no window. A window focused as it
    /// opens is tracked only by that observation, and the frontmost window
    /// is read only from an app that answered the scan, so a hung app delays
    /// no other trigger.
    ///
    /// The app that asked last may not be the one in front: an app losing
    /// the focus can post its own focus change after the next app's
    /// activation (Finder does, with no window, on the real Mac), and its
    /// request replaces the activated app's. Pairing that pid with the new
    /// app's window would match no tracked window and lose the activation
    /// (MVP 03 Issue 18). The activation carries when it was first asked
    /// for, even when a newer request's scan sends it, so `process` drops
    /// one that names a window koko parked since.
    package func requestScan(thenActivate pid: Int32? = nil) {
        if let pid {
            if activationAfterScan == nil { activationAskedAt = handledEventCount }
            activationAfterScan = pid
            activationNeedsFrontmost = false
        }
        scanning?.cancel()
        isScanInFlight = true
        scanning = Task {
            // Cancelled before it started, by a revocation or a newer request:
            // it reads no window.
            guard !Task.isCancelled else { return }
            let observation = await observeNow()
            guard !Task.isCancelled else { return }
            isScanInFlight = false
            guard let observation else {
                // The window list could not be read: the core hears nothing,
                // and a pending activation waits for the next scan. A real
                // Mac always lists some windows (menu bar, Dock), so no read
                // matches an empty set and the next window-id check asks again.
                if observedWindowIDs != nil { observedWindowIDs = [] }
                return
            }
            willSend(observation)
            send(.observed(observation), scanAskedAt: activationAskedAt, foreground: activationNoticeAfterScan)
            activationNoticeAfterScan = nil
            if let pid = activationAfterScan {
                activationAfterScan = nil
                let needsFrontmost = activationNeedsFrontmost
                activationNeedsFrontmost = false
                if !needsFrontmost || observation.frontmostPID == pid {
                    send(
                        .activated(pid: observation.frontmostPID ?? pid, focusedWindow: observation.frontmostWindow),
                        scanAskedAt: activationAskedAt)
                }
            }
        }
    }

    /// `requestScan(thenActivate:)` for a click on the Dock item of `pid`:
    /// the activation is sent only when `pid` is the app in front at that
    /// scan. A press and hold (the item's menu) or a drag to reorder the Dock
    /// activates nothing, and the app in front must not take it then. An
    /// activation another trigger already asked for is sent as asked.
    package func requestScan(thenActivateIfFrontmost pid: Int32) {
        let isAnotherPending = activationAfterScan != nil && !activationNeedsFrontmost
        requestScan(thenActivate: pid)
        activationNeedsFrontmost = !isAnotherPending
    }

    /// One observation of the current displays at the scheduler's time; nil
    /// when the window list cannot be read.
    func observeNow() async -> Observation? {
        await windowSystem.observe(displays: displayProvider.currentDisplays(), time: scheduler.now)
    }

    /// Remembers the windows the core is about to be told about, for the window-id check.
    func willSend(_ observation: Observation) {
        observedWindowIDs = Set(observation.windowList.map(\.windowID))
    }

    /// Starts the window-id check: every `windowListCheckInterval`, the
    /// CoreGraphics window ids are compared with those of the last
    /// observation sent, and a scan is requested only when they differ and
    /// no scan is in flight. A scan waiting on a hung app outlasts the
    /// interval, and a tick that replaced it would keep every window out
    /// for as long as the app hangs.
    func startWindowListCheck() {
        guard windowListTimer == nil else { return }
        scheduleWindowListCheck()
    }

    /// Stops the window-id check and cancels the scan in flight, so no
    /// `observed` reaches the core after services stop.
    func stopWindowListCheck() {
        windowListTimer?.cancel()
        windowListTimer = nil
        windowListCheck?.cancel()
        windowListCheck = nil
        scanning?.cancel()
        isScanInFlight = false
        activationAfterScan = nil
        activationNoticeAfterScan = nil
        latestAppActivationOrder = nil
    }

    private func scheduleWindowListCheck() {
        windowListTimer = scheduler.schedule(after: Self.windowListCheckInterval) { [weak self] in
            self?.checkWindowList()
        }
    }

    private func checkWindowList() {
        scheduleWindowListCheck()
        // SW-11: the check this tick replaces is cancelled, so only the newest one can ask for a scan.
        windowListCheck?.cancel()
        windowListCheck = Task {
            // Cancelled before it started, by a revocation or a newer tick: it reads nothing.
            guard !Task.isCancelled else { return }
            // No list this tick is no answer: the next tick asks again.
            guard let windowIDs = await windowSystem.windowIDs() else { return }
            // Before the launch's observation there is nothing to compare with.
            guard !Task.isCancelled, !isScanInFlight, let observedWindowIDs, windowIDs != observedWindowIDs else {
                return
            }
            requestScan()
        }
    }
}
