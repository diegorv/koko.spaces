/// Why a name cannot be given to a template you save, or to a variant of a
/// workspace.
package enum TemplateNameRefusal: Equatable, Sendable {
    /// Nothing but whitespace and newlines.
    case blank
    /// A built-in template or one of yours already has it, ignoring case;
    /// for a variant, another variant of the same workspace has it.
    case taken
}
