/// An accordion mark as a template or a variant in `settings.json` keeps it:
/// the zone it marks by its number, from 1, as build mode draws it, and its
/// direction.
package struct TemplateAccordion: Codable, Equatable, Sendable {
    package let zone: Int
    package let direction: AccordionDirection

    package init(zone: Int, direction: AccordionDirection) {
        self.zone = zone
        self.direction = direction
    }

    /// The marks of `zones` in layout order, numbered from 1.
    package static func marks(of zones: [Zone]) -> [TemplateAccordion] {
        zones.enumerated().compactMap { index, zone in
            zone.accordion.map { TemplateAccordion(zone: index + 1, direction: $0) }
        }
    }

    /// `zones` with the marks of `accordions` set: each mark on the zone with
    /// its number, every other zone unmarked.
    package static func zones(_ zones: [Zone], marked accordions: [TemplateAccordion]) -> [Zone] {
        zones.enumerated().map { index, zone in
            var zone = zone
            zone.accordion = accordions.first { $0.zone == index + 1 }?.direction
            return zone
        }
    }

    /// Reads the `accordions` of a template or a variant of `zoneCount`
    /// zones: a missing key or one that is not a list gives none; an entry
    /// that does not decode, names no zone or repeats a zone is dropped.
    static func decode<Key: CodingKey>(
        from container: KeyedDecodingContainer<Key>, forKey key: Key, zoneCount: Int
    ) -> [TemplateAccordion] {
        let entries = (try? container.decodeIfPresent([Entry].self, forKey: key)) ?? []
        var seen: Set<Int> = []
        return entries.compactMap(\.accordion).filter {
            $0.zone >= 1 && $0.zone <= zoneCount && seen.insert($0.zone).inserted
        }
    }

    /// One list entry, nil when it does not decode, so one bad entry does
    /// not drop the others.
    private struct Entry: Decodable {
        let accordion: TemplateAccordion?

        init(from decoder: any Decoder) throws {
            accordion = try? TemplateAccordion(from: decoder)
        }
    }
}
