/// Turns a scan into at most one tip. Rules read nothing but the input: the
/// tree, its projects and the environment's settings.
public protocol TipRule: Sendable {
    /// Becomes the tip's `id`.
    var id: String { get }
    var kind: TipKind { get }
    /// `nil` when the scan shows too little to go on, or the user already
    /// follows the advice.
    func tip(for input: TipInput) -> Tip?
}
