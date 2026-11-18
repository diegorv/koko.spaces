import KokoCore

extension Engine {
    /// Sends `launched` with the displays and the boot session. No runtime
    /// state is read yet, so there is no persisted state.
    package func launch() {
        let observation = Observation(displays: displayProvider.currentDisplays())
        send(.launched(persisted: nil, observation: observation, bootSession: bootSession))
    }
}
