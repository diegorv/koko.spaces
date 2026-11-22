/// The apps a variant in `settings.json` seats in one of its zones: the zone
/// by its number, from 1, as build mode draws it, and its apps in the order
/// they were seated.
package struct VariantSeat: Codable, Equatable, Sendable {
    package let zone: Int
    package let apps: [BundleID]

    package init(zone: Int, apps: [BundleID]) {
        self.zone = zone
        self.apps = apps
    }

    /// The seats of `arrangement`, its zones in layout order, numbered from 1.
    package static func seats(of arrangement: Arrangement) -> [VariantSeat] {
        (arrangement.zoneLayout?.zones ?? []).enumerated().compactMap { index, zone in
            arrangement.seats[zone.id].map { VariantSeat(zone: index + 1, apps: $0) }
        }
    }

    /// `seats` as an arrangement's, on `zones`: zone n is the n-th zone, and
    /// a number past them is dropped.
    package static func arrangementSeats(_ seats: [VariantSeat], on zones: [Zone]) -> [ZoneID: [BundleID]] {
        var result: [ZoneID: [BundleID]] = [:]
        for seat in seats where zones.indices.contains(seat.zone - 1) {
            result[zones[seat.zone - 1].id, default: []] += seat.apps
        }
        return result
    }

    /// Reads the `seats` of a variant of `zoneCount` zones: a missing key or
    /// one that is not a list gives none; an entry that does not decode or
    /// names no zone is dropped, an app already named by an earlier entry
    /// (or earlier in the same one) is left out, an entry left with no app
    /// is dropped, and a zone named again joins its first entry.
    static func decode<Key: CodingKey>(
        from container: KeyedDecodingContainer<Key>, forKey key: Key, zoneCount: Int
    ) -> [VariantSeat] {
        let entries = (try? container.decodeIfPresent([Entry].self, forKey: key)) ?? []
        var seen: Set<BundleID> = []
        var seats: [VariantSeat] = []
        for seat in entries.compactMap(\.seat) where seat.zone >= 1 && seat.zone <= zoneCount {
            let apps = seat.apps.filter { seen.insert($0).inserted }
            guard !apps.isEmpty else { continue }
            if let first = seats.firstIndex(where: { $0.zone == seat.zone }) {
                seats[first] = VariantSeat(zone: seat.zone, apps: seats[first].apps + apps)
            } else {
                seats.append(VariantSeat(zone: seat.zone, apps: apps))
            }
        }
        return seats
    }

    /// One list entry, nil when it does not decode, so one bad entry does
    /// not drop the others.
    private struct Entry: Decodable {
        let seat: VariantSeat?

        init(from decoder: any Decoder) throws {
            seat = try? VariantSeat(from: decoder)
        }
    }
}
