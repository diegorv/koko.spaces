/// One rectangle of a zone layout, with the id placements refer to it by.
package struct Zone: Codable, Equatable, Sendable {
    package let id: ZoneID
    package var rect: ZoneRect

    package init(id: ZoneID, rect: ZoneRect) {
        self.id = id
        self.rect = rect
    }
}
