/// Many Python virtual environments installed by pip, where uv would install
/// them from one cache by cloning files.
public struct PythonVenvsRule: TipRule {
    public static let minimumEnvironments = 5
    public static let minimumTotalSize: Int64 = 1_000_000_000

    public let id = "python-venvs"
    public let kind = TipKind.alternative

    public init() {}

    public func tip(for input: TipInput) -> Tip? {
        let evidence = input.rebuildableEvidence(named: [".venv", "venv"], ecosystem: .python) {
            !$0.managers.contains(.uv)
        }
        let total = evidence.totalSize
        guard evidence.count >= Self.minimumEnvironments, total >= Self.minimumTotalSize else { return nil }

        return Tip(
            id: id, kind: kind, ecosystem: .python,
            title: localized("Install Python environments from one cache with uv"),
            detail: localized("""
                \(evidence.count) virtual environments in projects that do not use uv each hold a full copy \
                of their packages. uv installs packages from one global cache and, on macOS and Linux, clones \
                the files (copy-on-write), so environments share their data with the cache.
                """),
            involvedSize: total, evidence: evidence,
            snippet: .command("uv venv && uv pip install -r requirements.txt"),
            caveats: [
                localized("""
                    Cloning needs the environment on the same volume as uv's cache; otherwise uv falls back to \
                    copying.
                    """),
                localized("""
                    Disk usage tools, this one included, count each cloned file at full size even though clones \
                    share space on disk.
                    """),
                localized("For a project with a pyproject.toml, use `uv pip install -r pyproject.toml` instead."),
            ],
            learnMore: "https://docs.astral.sh/uv/concepts/cache/"
        )
    }
}
