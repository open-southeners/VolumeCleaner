/// Runs tip rules over a scan.
public enum TipEngine {
    /// Tips of the given kinds, biggest `involvedSize` first. Tips without
    /// evidence are dropped whatever the rule says.
    public static func tips(
        for input: TipInput,
        rules: [any TipRule] = TipCatalog.all,
        kinds: Set<TipKind> = Set(TipKind.allCases)
    ) -> [Tip] {
        rules
            .filter { kinds.contains($0.kind) }
            .compactMap { $0.tip(for: input) }
            .filter { !$0.evidence.isEmpty }
            .sorted { $0.involvedSize != $1.involvedSize ? $0.involvedSize > $1.involvedSize : $0.id < $1.id }
    }
}
