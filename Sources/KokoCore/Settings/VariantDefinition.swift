/// One variant of a numbered workspace as `settings.json` lists it: its name
/// and its zones in the current display configuration, as fractions of the
/// visible frame (no zones for a variant without any). koko writes these
/// from the runtime state and reads them back at launch, so variants can
/// be made and edited by hand while koko is quit.
package struct VariantDefinition: Codable, Equatable, Sendable {
    package var name: String
    package var zones: [ZoneRect]

    package init(name: String, zones: [ZoneRect]) {
        self.name = name
        self.zones = zones
    }
}
