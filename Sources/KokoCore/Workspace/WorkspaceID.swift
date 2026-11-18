/// A workspace's own id, minted from a counter in the state (SW-43). Creation
/// order is id order.
package struct WorkspaceID: Hashable, Sendable {
    package let rawValue: Int

    package init(rawValue: Int) {
        self.rawValue = rawValue
    }
}
