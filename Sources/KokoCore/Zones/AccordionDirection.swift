/// Which way the windows of an accordion zone are offset: `horizontal`
/// shows their edges left and right, `vertical` top and bottom
/// (AeroSpace's h_accordion and v_accordion).
package enum AccordionDirection: String, Codable, CaseIterable, Sendable {
    case horizontal
    case vertical
}
