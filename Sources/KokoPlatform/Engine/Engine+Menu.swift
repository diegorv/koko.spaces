import KokoCore

extension Engine {
    /// Sends the event of the menu item the user chose, behind every event
    /// sent before it; an item the app handles itself sends nothing.
    package func choose(_ item: StatusMenuModel.Item) {
        guard let action = item.action else { return }
        send(action)
    }
}
