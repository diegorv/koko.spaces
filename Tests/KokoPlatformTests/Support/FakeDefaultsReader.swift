import KokoPlatform

/// A defaults domain held in memory; a key that is not in `values` is absent.
struct FakeDefaultsReader: DefaultsReader {
    var values: [String: Bool]

    func bool(forKey key: String) -> Bool? {
        values[key]
    }
}
