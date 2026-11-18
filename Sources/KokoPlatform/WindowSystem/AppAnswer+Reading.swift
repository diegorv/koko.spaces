import KokoCore

extension AppAnswer {
    /// The app's entry in the observation, from how its read ended. Every
    /// failure, a timeout included, is `notAnswering`: an app is never reported
    /// as having no windows because it did not answer.
    package init(reading result: Result<[WindowCandidate], any Error>) {
        switch result {
        case .success(let windows): self = .answered(windows)
        case .failure: self = .notAnswering
        }
    }
}
