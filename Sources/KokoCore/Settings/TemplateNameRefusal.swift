/// Why a name cannot be given to a template you save.
package enum TemplateNameRefusal: Equatable, Sendable {
    /// Nothing but whitespace and newlines.
    case blank
    /// A built-in template or one of yours already has it, ignoring case.
    case taken
}
