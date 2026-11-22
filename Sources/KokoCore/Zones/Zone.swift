/// One rectangle of a zone layout, with the id placements refer to it by.
package struct Zone: Codable, Equatable, Sendable {
    package let id: ZoneID
    package var rect: ZoneRect
    /// How the windows placed here are offset so the edges of those behind
    /// the front one show; nil for an ordinary zone, whose windows overlap
    /// exactly. Written only when set.
    package var accordion: AccordionDirection?

    package init(id: ZoneID, rect: ZoneRect, accordion: AccordionDirection? = nil) {
        self.id = id
        self.rect = rect
        self.accordion = accordion
    }
}
