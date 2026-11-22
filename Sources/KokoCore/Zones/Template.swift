/// A reusable zone layout the user picks from. Choosing one copies its zones
/// into the workspace, so later edits never flow back here. Its zones are
/// fractions of a display's visible frame, so it fits any display size.
package struct Template: Equatable, Sendable {
    package let name: String
    package let zones: [ZoneRect]
    /// The accordion marks of its zones; a built-in template has none.
    package let accordions: [TemplateAccordion]

    package init(name: String, zones: [ZoneRect], accordions: [TemplateAccordion] = []) {
        self.name = name
        self.zones = zones
        self.accordions = accordions
    }
}

/// `accordions` is written only when there are some, so a template saved
/// before accordion zones round-trips unchanged, and a bad mark is dropped
/// rather than the template (`TemplateAccordion.decode`).
extension Template: Codable {
    private enum CodingKeys: String, CodingKey {
        case name, zones, accordions
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let zones = try container.decode([ZoneRect].self, forKey: .zones)
        self.init(
            name: try container.decode(String.self, forKey: .name), zones: zones,
            accordions: TemplateAccordion.decode(from: container, forKey: .accordions, zoneCount: zones.count))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(zones, forKey: .zones)
        if !accordions.isEmpty { try container.encode(accordions, forKey: .accordions) }
    }
}
