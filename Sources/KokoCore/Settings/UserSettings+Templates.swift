import Foundation

extension UserSettings {
    /// Why `name` cannot be given to a new template, nil when it can. The
    /// name counts without its surrounding whitespace and newlines; one a
    /// built-in template or one of yours has, ignoring case, is taken, so
    /// each template is known by its name.
    package func refusal(forTemplateName name: String) -> TemplateNameRefusal? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .blank }
        let isTaken = (BuiltInTemplates.all + templates).contains {
            $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
        return isTaken ? .taken : nil
    }

    /// Adds a template of `zones` named `name` without its surrounding
    /// whitespace, after the ones saved before it. A refused name or no
    /// zones changes nothing. Returns whether the template was added.
    package mutating func saveTemplate(named name: String, zones: [ZoneRect]) -> Bool {
        guard refusal(forTemplateName: name) == nil, !zones.isEmpty else { return false }
        templates.append(Template(name: name.trimmingCharacters(in: .whitespacesAndNewlines), zones: zones))
        return true
    }
}
