import AppKit

/// A language the app is translated into, and the user's choice among them.
///
/// The choice is the app's own `AppleLanguages` default: the same setting as
/// System Settings › General › Language & Region › Applications. macOS reads it
/// when the app starts, so a new choice applies after a relaunch.
struct AppLanguage: Identifiable, Hashable {
    /// The languages of the app's string catalogs.
    static let all = ["en", "es", "ca", "fr", "de", "it", "pt-BR"].map(AppLanguage.init)

    let code: String

    var id: String { code }

    /// The language's name in that language, e.g. "Español" or "Català".
    var name: String {
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.capitalized(with: locale) ?? code
    }

    private static let key = "AppleLanguages"

    /// The language chosen for this app, or `nil` to follow the Mac's languages.
    static var chosen: String? {
        get { (UserDefaults.standard.persistentDomain(forName: bundleID)?[key] as? [String])?.first }
        set {
            if let newValue {
                UserDefaults.standard.set([newValue], forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
    }

    /// Whether the app would start in another language than the one it shows now.
    static var needsRelaunch: Bool {
        let preferences = chosen.map { [$0] }
            ?? UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?[key] as? [String]
            ?? []
        let next = Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: preferences).first
        return next != Bundle.main.preferredLocalizations.first
    }

    /// Opens a new copy of the app and quits this one.
    @MainActor static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            guard error == nil else { return }
            Task { @MainActor in NSApp.terminate(nil) }
        }
    }

    private static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.opensoutheners.VolumeCleaner" }
}
