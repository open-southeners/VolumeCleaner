/// Xcode archives, which pile up with every build made for distribution and
/// cannot be rebuilt.
public struct XcodeArchivesRule: TipRule {
    public static let path = "~/Library/Developer/Xcode/Archives"
    public static let minimumTotalSize: Int64 = 2_000_000_000

    public let id = "xcode-archives"
    public let kind = TipKind.review

    public init() {}

    public func tip(for input: TipInput) -> Tip? {
        guard let archives = input.node(at: Self.path), archives.isDirectory,
              archives.size >= Self.minimumTotalSize
        else { return nil }
        let base = input.environment.expand(Self.path)
        // Archives sit in one folder per day; list the archives where the
        // scan kept them, the day folder otherwise.
        let evidence = archives.children
            .filter(\.isDirectory)
            .flatMap { day -> [TipEvidence] in
                let dayPath = PathUtilities.join(base, day.name)
                let listed = day.children.filter { $0.name.hasSuffix(".xcarchive") }
                guard !listed.isEmpty else { return [TipEvidence(path: dayPath, size: day.size)] }
                return listed.map { TipEvidence(path: PathUtilities.join(dayPath, $0.name), size: $0.size) }
            }
            .biggestFirst()

        return Tip(
            id: id, kind: kind, ecosystem: .apple,
            title: localized("Review old Xcode archives"),
            detail: localized("""
                Xcode keeps every archive you create. Archives cannot be rebuilt exactly, and Apple advises \
                keeping the one of each build you distribute to read its crash reports. Review them in Xcode's \
                Organizer (Window > Organizer) and delete the ones you no longer need.
                """),
            involvedSize: archives.size, evidence: evidence,
            caveats: [
                localized("An archive holds the debug symbols needed to make sense of crash reports from that build."),
                localized("Archives of test builds you never distributed are usually safe to delete."),
            ],
            learnMore: "https://developer.apple.com/documentation/xcode/building-your-app-to-include-debugging-information"
        )
    }
}
