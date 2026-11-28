/// A recommendation drawn from a scan: a setting, another tool or something
/// to review that would change how much space the user's tools take.
public struct Tip: Sendable, Identifiable, Equatable {
    /// The rule that produced it, stable between scans (e.g. `bun-global-store`).
    public let id: String
    public let kind: TipKind
    public let ecosystem: Ecosystem?
    /// Short, in sentence case.
    public let title: String
    /// One to three plain sentences: what was found, what the change does and
    /// its main caveat.
    public let detail: String
    /// Combined size of what the tip is about. Not a promised saving.
    public let involvedSize: Int64
    /// What the tip is based on, biggest first. Never empty.
    public let evidence: [TipEvidence]
    public let snippet: TipSnippet?
    public let caveats: [String]
    /// The tool's documentation on the subject.
    public let learnMore: String?

    public init(
        id: String, kind: TipKind, ecosystem: Ecosystem?, title: String, detail: String, involvedSize: Int64,
        evidence: [TipEvidence], snippet: TipSnippet? = nil, caveats: [String] = [], learnMore: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.ecosystem = ecosystem
        self.title = title
        self.detail = detail
        self.involvedSize = involvedSize
        self.evidence = evidence
        self.snippet = snippet
        self.caveats = caveats
        self.learnMore = learnMore
    }
}
