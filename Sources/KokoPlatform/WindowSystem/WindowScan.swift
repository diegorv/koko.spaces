import KokoCore

/// Reads every app's windows at once, each within a deadline, so a slow or
/// hung app never stalls the scan: it is reported as `notAnswering` and the
/// other apps' answers come back without it. The live and the fake window
/// systems both answer through here.
package enum WindowScan {
    /// How long one app's read may take. A tuning value: one read makes several
    /// Accessibility calls per window, each allowed the messaging timeout
    /// (SW-6), and may queue behind an earlier read the deadline cancelled, so
    /// it stays well above that timeout, or an app that answers every call but
    /// slowly would never be read. Not yet checked against many-window apps on
    /// a real Mac.
    package static let answerTimeout = Duration.seconds(3)

    /// One app's read: its window candidates, or a thrown error when it could
    /// not be read. It must end soon after it is cancelled.
    package typealias Read = @Sendable () async throws -> [WindowCandidate]

    /// The answer of each read, in the order of `reads`.
    package static func answers(to reads: [Read], within timeout: Duration = answerTimeout) async -> [AppAnswer] {
        await withTaskGroup(of: (index: Int, answer: AppAnswer).self) { group in
            for (index, read) in reads.enumerated() {
                group.addTask { (index, await answer(to: read, within: timeout)) }
            }
            var answers = Array(repeating: AppAnswer.notAnswering, count: reads.count)
            for await result in group {
                answers[result.index] = result.answer
            }
            return answers
        }
    }

    /// Races the read against the deadline and cancels whichever loses.
    private static func answer(to read: @escaping Read, within timeout: Duration) async -> AppAnswer {
        await withTaskGroup(of: Result<[WindowCandidate], any Error>.self) { group in
            group.addTask {
                do {
                    return .success(try await read())
                } catch {
                    return .failure(error)
                }
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return .failure(WindowScanError.timedOut)
            }
            let first = await group.next() ?? .failure(WindowScanError.timedOut)
            group.cancelAll()
            return AppAnswer(reading: first)
        }
    }
}
