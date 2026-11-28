/// Package managers of one folder, two bytes so every tree node can carry it.
public struct PackageManagerSet: OptionSet, Sendable, Hashable {
    public let rawValue: UInt16

    public init(rawValue: UInt16) {
        self.rawValue = rawValue
    }

    public init(_ manager: PackageManager) {
        rawValue = manager.bit
    }

    public init(_ managers: some Sequence<PackageManager>) {
        rawValue = managers.reduce(0) { $0 | $1.bit }
    }

    public func contains(_ manager: PackageManager) -> Bool {
        rawValue & manager.bit != 0
    }

    /// In declaration order of `PackageManager`.
    public var members: [PackageManager] {
        PackageManager.allCases.filter { contains($0) }
    }

    /// Ecosystems of the members, without repeats, in declaration order.
    public var ecosystems: [Ecosystem] {
        let present = Set(members.map(\.ecosystem))
        return Ecosystem.allCases.filter(present.contains)
    }
}
