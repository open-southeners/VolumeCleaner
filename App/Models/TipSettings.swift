import Foundation
import VolumeCleanerCore

/// The user's choices about which tips to show, kept in UserDefaults.
struct TipSettings: Equatable, Sendable {
    private static let suggestsAlternativesKey = "tipsSuggestAlternatives"
    private static let dormantDaysKey = "tipsDormantDays"

    static let dormantDaysRange = 30...720
    static let dormantDaysStep = 30

    /// Also suggest other tools that store the same things more compactly.
    var suggestsAlternatives = true
    /// Projects whose sources have not changed for this many days are dormant.
    var dormantDays = 180

    /// The kinds of tip to work out.
    var kinds: Set<TipKind> {
        var kinds = Set(TipKind.allCases)
        if !suggestsAlternatives {
            kinds.remove(.alternative)
        }
        return kinds
    }

    /// What the tip rules see, as of now.
    var environment: TipEnvironment {
        TipEnvironment(dormantDays: dormantDays)
    }

    static func load() -> TipSettings {
        let defaults = UserDefaults.standard
        var settings = TipSettings()
        if let stored = defaults.object(forKey: suggestsAlternativesKey) as? Bool {
            settings.suggestsAlternatives = stored
        }
        let days = defaults.integer(forKey: dormantDaysKey)
        if days > 0 {
            settings.dormantDays = min(max(days, dormantDaysRange.lowerBound), dormantDaysRange.upperBound)
        }
        return settings
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(suggestsAlternatives, forKey: Self.suggestsAlternativesKey)
        defaults.set(dormantDays, forKey: Self.dormantDaysKey)
    }
}
