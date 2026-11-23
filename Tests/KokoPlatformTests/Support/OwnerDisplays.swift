import KokoCore

/// The owner's MacBook Air and AW2724HF (ADR-0010), for the Engine tests:
/// the same values as the arrangements in `Tests/KokoCoreTests/Support/Fixtures.swift`.
enum OwnerDisplays {
    static let macBookID = DisplayID(uuid: "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13", index: 0)
    static let externalID = DisplayID(uuid: "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21", index: 0)

    /// Arrangement A: the MacBook, main, with the AW2724HF above it.
    static let arrangementA = [
        Display(
            id: macBookID, frame: Frame(x: 0, y: 0, width: 1470, height: 956),
            visibleFrame: Frame(x: 0, y: 33, width: 1470, height: 857), isMain: true),
        Display(
            id: externalID, frame: Frame(x: -242, y: -1080, width: 1920, height: 1080),
            visibleFrame: Frame(x: -242, y: -1050, width: 1920, height: 1050), isMain: false),
    ]

    /// Arrangement B: the AW2724HF, main, with the MacBook below it. The
    /// MacBook's visible frame there was never measured: the menu bar alone
    /// is taken off.
    static let arrangementB = [
        Display(
            id: externalID, frame: Frame(x: 0, y: 0, width: 1920, height: 1080),
            visibleFrame: Frame(x: 0, y: 30, width: 1920, height: 1050), isMain: true),
        Display(
            id: macBookID, frame: Frame(x: 242, y: 1080, width: 1470, height: 956),
            visibleFrame: Frame(x: 242, y: 1113, width: 1470, height: 923), isMain: false),
    ]

    /// Arrangement "below": the MacBook, main, with the AW2724HF below it,
    /// left edges aligned, as `scripts/smoke.sh parking` places it. The Dock
    /// moves to the AW2724HF; its visible frame was measured on the owner's
    /// Mac (2026-11-23), the MacBook's there was not: it gets its Dock band
    /// back.
    static let below = [
        Display(
            id: macBookID, frame: Frame(x: 0, y: 0, width: 1470, height: 956),
            visibleFrame: Frame(x: 0, y: 33, width: 1470, height: 923), isMain: true),
        Display(
            id: externalID, frame: Frame(x: 0, y: 956, width: 1920, height: 1080),
            visibleFrame: Frame(x: 0, y: 1040, width: 1920, height: 930), isMain: false),
    ]

    /// The lid closed: the AW2724HF alone, as main. Its visible frame there
    /// was never measured: the menu bar alone is taken off.
    static let lidClosed = [
        Display(
            id: externalID, frame: Frame(x: 0, y: 0, width: 1920, height: 1080),
            visibleFrame: Frame(x: 0, y: 30, width: 1920, height: 1050), isMain: true)
    ]
}
