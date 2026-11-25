/// Which way a reorder moves a workspace's number: `right` to the next
/// number up, `left` to the next one down (⌃⌥⌘→, ⌃⌥⌘←).
package enum ReorderDirection: Equatable, Sendable {
    case right, left
}
