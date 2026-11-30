/// A Settings name field's text against the name it renames (the
/// Workspaces page's workspace name, the Displays page's slot). Only text
/// the owner typed is ever sent, so a field that still has focus cannot send
/// a stale name back over a rename made elsewhere (the CLI, the menu).
package struct NameDraft: Equatable, Sendable {
    package private(set) var text: String
    /// The owner typed since the text last matched the name or was sent.
    package private(set) var isEdited = false

    package init(name: String) {
        text = name
    }

    /// The owner typed `text` in the field showing `name`.
    package mutating func edit(_ text: String, name: String) {
        self.text = text
        isEdited = text != name
    }

    /// The name changed, by a rename sent from here or made elsewhere. A
    /// field the owner is not typing in shows the new name.
    package mutating func nameChanged(to name: String) {
        if !isEdited { text = name }
    }

    /// On Return or when the field loses focus: the text to rename to, or
    /// nil when the owner typed nothing new. A refused rename leaves its
    /// text in the field and is not sent again.
    package mutating func commit(name: String) -> String? {
        defer { isEdited = false }
        guard isEdited, text != name else { return nil }
        return text
    }
}
