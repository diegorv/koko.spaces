import Foundation

extension UserSettings {
    /// Why `name` cannot be given to a template, nil when it can. The name
    /// counts without its surrounding whitespace and newlines; one a
    /// built-in template or one of yours has, ignoring case, is taken, so
    /// each template is known by its name. When `current` names one of
    /// yours, the one being renamed, its own name is not taken.
    package func refusal(forTemplateName name: String, renaming current: String? = nil) -> TemplateNameRefusal? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .blank }
        let renamed = current.flatMap(indexOfTemplate(named:))
        let others = BuiltInTemplates.all + templates.enumerated().filter { $0.offset != renamed }.map(\.element)
        let isTaken = others.contains { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }
        return isTaken ? .taken : nil
    }

    /// Adds a template of `zones` and their `accordions` marks named `name`
    /// without its surrounding whitespace, after the ones saved before it. A
    /// refused name or no zones changes nothing. Returns whether the
    /// template was added.
    package mutating func saveTemplate(
        named name: String, zones: [ZoneRect], accordions: [TemplateAccordion] = []
    ) -> Bool {
        guard refusal(forTemplateName: name) == nil, !zones.isEmpty else { return false }
        templates.append(
            Template(name: name.trimmingCharacters(in: .whitespacesAndNewlines), zones: zones, accordions: accordions))
        return true
    }

    /// Gives your template named `current` (ignoring case) the name `name`
    /// without its surrounding whitespace, keeping its zones, their marks and
    /// its place.
    /// A built-in template, a name none of yours has and a refused new name
    /// change nothing. Returns whether the template was renamed.
    package mutating func renameTemplate(named current: String, to name: String) -> Bool {
        guard let index = indexOfTemplate(named: current), refusal(forTemplateName: name, renaming: current) == nil
        else { return false }
        templates[index] = Template(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines), zones: templates[index].zones,
            accordions: templates[index].accordions)
        return true
    }

    /// Replaces the zones and marks of your template named `name` (ignoring
    /// case) with `zones` and `accordions`, keeping its name and its place. A
    /// built-in template, a name none of yours has and no zones change
    /// nothing. Returns whether the template was overwritten.
    package mutating func overwriteTemplate(
        named name: String, with zones: [ZoneRect], accordions: [TemplateAccordion] = []
    ) -> Bool {
        guard let index = indexOfTemplate(named: name), !zones.isEmpty else { return false }
        templates[index] = Template(name: templates[index].name, zones: zones, accordions: accordions)
        return true
    }

    /// The first of your templates named `name`, ignoring case. Built-in
    /// templates are not in the settings, so their names find none.
    package func indexOfTemplate(named name: String) -> Int? {
        templates.firstIndex { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}
