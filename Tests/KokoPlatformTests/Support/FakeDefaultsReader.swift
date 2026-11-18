import KokoPlatform

/// A defaults domain held in memory; a key that is not in `values` is absent.
/// A class, so a test can change the domain while koko runs.
final class FakeDefaultsReader: DefaultsReader {
    var values: [String: Bool]

    init(values: [String: Bool]) {
        self.values = values
    }

    func bool(forKey key: String) -> Bool? {
        values[key]
    }
}
