import Foundation
import Testing

/// Makes the core's text English whatever the Mac's languages, so tests can
/// compare it. Every suite carries it: Swift Testing builds suite traits while
/// planning the run, so English is in place before any test looks text up
/// (the language is chosen once, on the first lookup). Only this process is
/// affected; nothing is written to the user's defaults.
struct EnglishText: SuiteTrait {
    private static let applied: Bool = {
        #if canImport(Darwin)
        UserDefaults.standard.setVolatileDomain(["AppleLanguages": ["en"]], forName: UserDefaults.argumentDomain)
        #endif
        return true
    }()

    init() {
        _ = Self.applied
    }
}

extension Trait where Self == EnglishText {
    static var englishText: Self { EnglishText() }
}
