// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/Zones.swift (BuiltinZoneSets).

/// The templates that ship with the app, in the order the build-mode panel lists them.
package enum BuiltInTemplates {
    /// Zones appear on every drag, so a one-zone default would maximise every
    /// dragged window.
    package static let defaultName = "Halves"

    package static let all: [Template] = [
        Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)]),
        Template(name: "Halves", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]),
        Template(
            name: "Thirds",
            zones: [ZoneRect(0, 0, 1.0 / 3, 1), ZoneRect(1.0 / 3, 0, 1.0 / 3, 1), ZoneRect(2.0 / 3, 0, 1.0 / 3, 1)]),
        Template(name: "60 / 40", zones: [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 1)]),
        Template(name: "40 / 60", zones: [ZoneRect(0, 0, 0.4, 1), ZoneRect(0.4, 0, 0.6, 1)]),
        Template(
            name: "Quarters",
            zones: [
                ZoneRect(0, 0, 0.5, 0.5), ZoneRect(0.5, 0, 0.5, 0.5),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.5, 0.5, 0.5),
            ]),
        Template(
            name: "Priority",
            zones: [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 0.5), ZoneRect(0.6, 0.5, 0.4, 0.5)]),
    ]
}
