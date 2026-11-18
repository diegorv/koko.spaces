// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/Clamped.swift.

extension Comparable {
    /// The value, moved to the nearest end of `range` when it falls outside it.
    package func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
