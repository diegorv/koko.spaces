import Foundation

/// The socket's wire format between the app and the `koko` binary, which
/// ship in the same bundle (ADR-0013). Every message carries `protocol`;
/// the socket is not a file, so it has no `schemaVersion` (SW-35).
package enum CommandProtocol {
    /// The protocol both sides speak.
    package static let version = 1

    /// One message as one line of JSON with sorted keys, without its newline.
    package static func encode(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
}
