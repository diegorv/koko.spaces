import Foundation
import KokoCore
import os

/// Carries out the core's effects through the window system, one after
/// another in the order the core returned them (restores, parks, focus). A
/// service: it runs only while koko is trusted, so after a revocation no
/// window is touched, even in the middle of a batch.
@MainActor
final class EffectDispatcher: Service {
    private static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "effects")

    private let windowSystem: any WindowSystem
    private var isRunning = false

    init(windowSystem: any WindowSystem) {
        self.windowSystem = windowSystem
    }

    func start() {
        isRunning = true
    }

    func stop() {
        isRunning = false
    }

    /// Carries out `effects` while the service runs. A failed effect is
    /// logged and the next one still runs.
    func dispatch(_ effects: [Effect]) async {
        for effect in effects {
            guard isRunning else { return }
            do {
                // SW-40: every effect case is carried out here.
                switch effect {
                case .restore(_, let binding, let frame):
                    try await windowSystem.restore(binding, to: frame)
                case .park(_, let binding, let position):
                    try await windowSystem.park(binding, at: position)
                case .focus(_, let binding):
                    try await windowSystem.focus(binding)
                }
            } catch {
                // SW-28: only the error's type and code are public.
                let type = String(describing: Swift.type(of: error))
                let code = (error as NSError).code
                Self.logger.error(
                    "effect not carried out: \(type, privacy: .public) \(code, privacy: .public) \(error, privacy: .private)"
                )
            }
        }
    }
}
