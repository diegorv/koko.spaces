/// One variant of a numbered workspace as `settings.json` lists it: its name,
/// its zones in the current display configuration, as fractions of the
/// visible frame (no zones for a variant without any), and their accordion
/// marks. koko writes these from the runtime state and reads them back at
/// launch, so variants can be made and edited by hand while koko is quit.
package struct VariantDefinition: Equatable, Sendable {
    package var name: String
    package var zones: [ZoneRect]
    package var accordions: [TemplateAccordion]

    package init(name: String, zones: [ZoneRect], accordions: [TemplateAccordion] = []) {
        self.name = name
        self.zones = zones
        self.accordions = accordions
    }
}

/// `accordions` as a template's: written only when there are some, a bad
/// mark dropped (`TemplateAccordion.decode`).
extension VariantDefinition: Codable {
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
