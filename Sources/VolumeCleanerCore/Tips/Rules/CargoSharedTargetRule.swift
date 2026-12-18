/// Cargo projects that each build into their own `target` folder, where one
/// user-wide `target-dir` would put all build output in one place.
public struct CargoSharedTargetRule: TipRule {
    public static let minimumProjects = 3
    public static let minimumTotalSize: Int64 = 2_000_000_000

    /// Variables that already move build output out of the projects.
    static let environmentVariables = ["CARGO_TARGET_DIR", "CARGO_BUILD_TARGET_DIR", "CARGO_BUILD_BUILD_DIR"]
    /// Keys of the `[build]` table that do the same.
    static let configKeys = ["target-dir", "build-dir"]

    public let id = "cargo-shared-target"
    public let kind = TipKind.setting

    public init() {}

    public func tip(for input: TipInput) -> Tip? {
        let evidence = input.rebuildableEvidence(named: ["target"], ecosystem: .rust) { $0.managers.contains(.cargo) }
        let total = evidence.totalSize
        guard evidence.count >= Self.minimumProjects, total >= Self.minimumTotalSize else { return nil }

        let environment = input.environment
        if Self.environmentVariables.contains(where: { environment.environmentValue($0) != nil }) { return nil }
        let cargoHome = environment.environmentValue("CARGO_HOME") ?? "~/.cargo"
        // Cargo reads both; the legacy name wins when both exist.
        for name in ["config", "config.toml"] {
            guard let text = environment.contents(ofFile: PathUtilities.join(cargoHome, name)) else { continue }
            let settings = TOMLSettings(text)
            if Self.configKeys.contains(where: { settings.value($0, in: "build") != nil }) { return nil }
        }

        let sharedFolder = PathUtilities.join(environment.expand(cargoHome), "target")
        return Tip(
            id: id, kind: kind, ecosystem: .rust,
            title: localized("Build all Cargo projects into one target folder"),
            detail: localized("""
                \(evidence.count) Cargo projects each keep their build output in their own target folder, \
                and Cargo does not remove old build output on its own. With `target-dir` set in your user \
                configuration, every project builds into one folder you can measure and clear in one go.
                """),
            involvedSize: total, evidence: evidence,
            snippet: .config(
                file: PathUtilities.join(cargoHome, "config.toml"),
                text: "[build]\ntarget-dir = \"\(sharedFolder)\""
            ),
            caveats: [
                localized("""
                    `cargo clean` without options deletes the whole target folder, which then holds the build output \
                    of every project.
                    """),
                localized("""
                    Binaries end up in the shared folder instead of each project's target/debug or target/release; \
                    scripts that expect them there need the new path.
                    """),
                localized("`CARGO_TARGET_DIR` and a project's own .cargo/config.toml take precedence over this setting."),
                localized("""
                    With Cargo 1.91 or later, `build-dir` instead moves only the intermediate build files and leaves \
                    the final binaries in each project.
                    """),
                localized("""
                    Existing target folders are not moved or removed; delete them once the projects have been built \
                    again.
                    """),
            ],
            learnMore: "https://doc.rust-lang.org/cargo/reference/config.html#buildtarget-dir"
        )
    }
}
