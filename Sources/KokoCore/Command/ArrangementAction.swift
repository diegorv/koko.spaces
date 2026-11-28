/// One `koko arrangement` change of the saved arrangements of the active
/// profile. A combination is as typed, nil for the connected one.
package enum ArrangementAction: Equatable, Sendable {
    /// `koko arrangement save`: the connected combination's.
    case save
    /// `koko arrangement apply [<combination>]`.
    case apply(combination: String?)
    /// `koko arrangement remove [<combination>]`.
    case remove(combination: String?)
}
