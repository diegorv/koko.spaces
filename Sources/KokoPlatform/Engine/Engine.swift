import Observation

// Scoped imports: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
// Code that needs the core's `Observation` lives in `Engine+Launch.swift`.
import struct KokoCore.BootSessionID
import enum KokoCore.Event
import struct KokoCore.WorkspaceState

/// The imperative shell around the core (SW-13): it owns the workspace state,
/// feeds events to `handle(_:)` one at a time on the main actor, and carries
/// out the effects that come back.
@MainActor
@Observable
package final class Engine {
    /// The state after the last event handled; the menu is drawn from it (SW-18).
    package private(set) var state = WorkspaceState()

    @ObservationIgnored let displayProvider: any DisplayProvider
    @ObservationIgnored let bootSession: BootSessionID
    /// SW-7, SW-12: one ordered stream, consumed by one loop, so no event is dropped or reordered.
    @ObservationIgnored private let events: AsyncStream<Event>
    @ObservationIgnored private let continuation: AsyncStream<Event>.Continuation
    @ObservationIgnored private var loop: Task<Void, Never>?

    package init(displayProvider: any DisplayProvider, bootSession: BootSessionID) {
        self.displayProvider = displayProvider
        self.bootSession = bootSession
        (events, continuation) = AsyncStream.makeStream(of: Event.self)
    }

    /// Starts the event loop and sends the launch.
    ///
    /// The loop holds `self` strongly and is never cancelled: the Engine lives as
    /// long as the app, and `finish()` is what ends the loop, after the queued
    /// events are handled. Cancelling it instead would drop those events (SW-7).
    package func start() {
        loop = Task { await self.run() }
        launch()
    }

    /// Queues an event behind every event sent before it.
    package func send(_ event: Event) {
        continuation.yield(event)
    }

    /// Ends the stream; the loop returns once the queued events are handled.
    package func finish() {
        continuation.finish()
    }

    /// The serial event loop. It runs until `finish()`.
    package func run() async {
        for await event in events {
            for effect in state.handle(event) {
                // SW-40: every effect case is carried out here.
                switch effect {}
            }
        }
    }
}
