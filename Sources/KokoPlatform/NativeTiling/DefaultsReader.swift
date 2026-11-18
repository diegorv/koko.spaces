/// Reads Boolean values from one user-defaults domain (SW-15); never writes.
package protocol DefaultsReader {
    /// The key's value, or nil when the key is absent.
    func bool(forKey key: String) -> Bool?
}
