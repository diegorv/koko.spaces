import Observation

// Scoped import: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
import struct KokoCore.StatusMenuModel

/// What the status menu draws, republished only when it changes. The menu
/// reads `model` alone. Reading the Engine's state instead re-renders it on
/// every event, and the session mouse tap turns each click inside the open
/// menu into one; SwiftUI rebuilds an open submenu on each re-render, so a
/// click's mouse-up found no item to choose.
@MainActor
@Observable
package final class StatusMenuStore {
    package private(set) var model: StatusMenuModel
    @ObservationIgnored private var watching: Task<Void, Never>?

    /// - Parameter compute: the model from what it reads now, computed again
    ///   whenever any of that changes.
    package init(compute: @escaping @MainActor () -> StatusMenuModel) {
        model = compute()
        let models = Observations { @MainActor in compute() }
        watching = Task { [weak self] in
            for await model in models {
                guard let self else { return }
                if model != self.model { self.model = model }
            }
        }
    }

    isolated deinit {
        watching?.cancel()
    }
}
