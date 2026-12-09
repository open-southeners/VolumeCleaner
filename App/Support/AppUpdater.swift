import Foundation
import Observation
import Sparkle

/// In-app updates through Sparkle: checks the appcast each release publishes
/// (`SUFeedURL`, the latest GitHub release's `appcast.xml`), verifies the download
/// against `SUPublicEDKey`, and replaces the app.
///
/// Runs only in builds that can update themselves: release builds with a feed and a
/// public key, not Debug builds (they would replace a development build with the
/// release) and not while hosting tests.
@MainActor
@Observable
final class AppUpdater {
    /// Whether this build updates itself; Settings and the app menu hide the update
    /// controls when it doesn't.
    let isAvailable: Bool
    /// False while a check or an update is already running.
    private(set) var canCheckForUpdates = false
    /// Sparkle's own setting, also offered when it first asks on the second launch.
    var automaticallyChecksForUpdates: Bool {
        didSet { controller?.updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates }
    }
    private(set) var lastUpdateCheckDate: Date?

    @ObservationIgnored private let controller: SPUStandardUpdaterController?
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []

    init(info: [String: Any] = Bundle.main.infoDictionary ?? [:],
         environment: [String: String] = ProcessInfo.processInfo.environment) {
        #if DEBUG
        let isDebug = true
        #else
        let isDebug = false
        #endif
        isAvailable = Self.canUpdate(info: info, environment: environment, isDebug: isDebug)
        guard isAvailable else {
            controller = nil
            automaticallyChecksForUpdates = false
            return
        }
        let controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil
        )
        self.controller = controller
        let updater = controller.updater
        automaticallyChecksForUpdates = updater.automaticallyChecksForUpdates
        canCheckForUpdates = updater.canCheckForUpdates
        lastUpdateCheckDate = updater.lastUpdateCheckDate
        // The values come with the change: the updater's own properties are main-actor
        // isolated, and KVO may call from elsewhere.
        observations = [
            updater.observe(\.canCheckForUpdates, options: [.new]) { [weak self] _, change in
                let value = change.newValue ?? false
                Task { @MainActor in self?.canCheckForUpdates = value }
            },
            updater.observe(\.lastUpdateCheckDate, options: [.new]) { [weak self] _, change in
                let value = change.newValue ?? nil
                Task { @MainActor in self?.lastUpdateCheckDate = value }
            },
        ]
    }

    /// Checks now and shows the result (an update, or "you're up to date").
    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }

    /// A build updates itself when it has a feed and a public key to verify downloads
    /// with, and is neither a Debug build nor hosting tests.
    nonisolated static func canUpdate(info: [String: Any], environment: [String: String], isDebug: Bool) -> Bool {
        guard !isDebug, environment["XCTestConfigurationFilePath"] == nil else { return false }
        let feed = (info["SUFeedURL"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        let key = (info["SUPublicEDKey"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        return URL(string: feed)?.scheme == "https" && !key.isEmpty
    }
}
