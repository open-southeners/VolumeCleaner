/// Every tip VolumeCleaner knows. Adding one is a `TipRule` and a line here.
public enum TipCatalog {
    public static let all: [any TipRule] = [
        BunGlobalStoreRule(),
        CargoSharedTargetRule(),
        NpmSharedStoreRule(),
        YarnGlobalCacheRule(),
        PythonVenvsRule(),
        DormantProjectsRule(),
        XcodeArchivesRule(),
    ]

    public static func rule(withID id: String) -> (any TipRule)? {
        all.first { $0.id == id }
    }
}
