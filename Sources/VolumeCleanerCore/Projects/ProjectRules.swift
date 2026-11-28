#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

/// How a scan recognises projects and the folders their tools can rebuild.
/// Adding a package manager is a few lines in the two tables below.
enum ProjectRules {
    /// Files whose presence makes the folder holding them a project.
    static let markerFiles: [String: ProjectMarkers] = [
        "package-lock.json": .manager(.npm),
        "yarn.lock": .manager(.yarn),
        "pnpm-lock.yaml": .manager(.pnpm),
        "bun.lock": .manager(.bun),
        "bun.lockb": .manager(.bun),
        "package.json": .packageJSON,
        "composer.lock": .manager(.composer),
        "composer.json": .manager(.composer),
        "Cargo.toml": .manager(.cargo),
        "go.mod": .manager(.goModules),
        "Podfile.lock": .manager(.cocoapods),
        "Podfile": .manager(.cocoapods),
        "Package.swift": .manager(.swiftPM),
        "uv.lock": .manager(.uv),
        "poetry.lock": .manager(.poetry),
        "requirements.txt": .manager(.pip),
        "pyproject.toml": .pyproject,
        "gradlew": .manager(.gradle),
        "build.gradle": .manager(.gradle),
        "build.gradle.kts": .manager(.gradle),
        "settings.gradle": .manager(.gradle),
        "settings.gradle.kts": .manager(.gradle),
        "pom.xml": .manager(.maven),
    ]

    /// Folders a tool fills and can fill again. Each is rebuildable only when
    /// its own folder holds one of the markers listed, so a `vendor` or `build`
    /// folder of anything else is left alone; the first rule that matches gives
    /// the ecosystem.
    static let rebuildableFolders: [String: [(requires: ProjectMarkers, ecosystem: Ecosystem)]] = [
        "node_modules": [(nodeMarkers, .node)],
        "vendor": [(.manager(.composer), .php)],
        "target": [(.manager(.cargo), .rust), (.manager(.maven), .jvm)],
        "Pods": [(.manager(.cocoapods), .apple)],
        ".build": [(.manager(.swiftPM), .apple)],
        ".venv": [(pythonMarkers, .python)],
        "venv": [(pythonMarkers, .python)],
        ".gradle": [(.manager(.gradle), .jvm)],
        "build": [(.manager(.gradle), .jvm)],
    ]

    static let nodeManagers = PackageManagerSet([.npm, .yarn, .pnpm, .bun])
    private static let nodeMarkers = ProjectMarkers.managers(.npm, .yarn, .pnpm, .bun).union(.packageJSON)
    private static let pythonMarkers = ProjectMarkers.managers(.uv, .poetry, .pip).union(.pyproject)

    // MARK: - Matching

    /// Markers given by one entry of a folder. Nearly every name is turned
    /// away by its first byte and length before any string is made.
    static func markers(nameBytes: UnsafeBufferPointer<UInt8>, isDirectory: Bool) -> ProjectMarkers {
        guard let first = nameBytes.first, mightMatch(first: first, length: nameBytes.count) else { return [] }
        return markers(matching: String(decoding: nameBytes, as: UTF8.self), isDirectory: isDirectory)
    }

    static func markers(name: String, isDirectory: Bool) -> ProjectMarkers {
        let utf8 = name.utf8
        guard let first = utf8.first, mightMatch(first: first, length: utf8.count) else { return [] }
        return markers(matching: name, isDirectory: isDirectory)
    }

    /// The ecosystem of a folder named `name` when its parent holds `markers`,
    /// or `nil` when it is not a rebuildable folder there.
    static func rebuildableEcosystem(folder name: String, besides markers: ProjectMarkers) -> Ecosystem? {
        guard !markers.isEmpty, let rules = rebuildableFolders[name] else { return nil }
        return rules.first { !markers.isDisjoint(with: $0.requires) }?.ecosystem
    }

    /// The ecosystem of the folder at `path` when the folder next to it holds
    /// the markers that make it rebuildable, or `nil` when it is not one (or
    /// no longer is). Reads the parent folder, not the scan.
    static func rebuildableEcosystem(at path: String) -> Ecosystem? {
        var components = path.split(separator: "/").map(String.init)
        guard let name = components.popLast(), isRebuildableName(name) else { return nil }
        let parent = "/" + components.joined(separator: "/")
        return rebuildableEcosystem(folder: name, besides: markers(in: parent))
    }

    /// Markers of the folder at `path`, found by looking each known name up
    /// rather than listing the folder. For the root of a scan, whose parent is
    /// not scanned.
    static func markers(in path: String) -> ProjectMarkers {
        var found: ProjectMarkers = []
        for (name, markers) in markerFiles {
            if let stat = EntryStat.of(PathUtilities.join(path, name)), stat.kind != .directory {
                found.formUnion(markers)
            }
        }
        if EntryStat.of(PathUtilities.join(path, "node_modules"))?.kind == .directory {
            found.formUnion(.nodeModules)
        }
        return found
    }

    static func isRebuildableName(_ name: String) -> Bool {
        rebuildableFolders[name] != nil
    }

    private static func markers(matching name: String, isDirectory: Bool) -> ProjectMarkers {
        if isDirectory {
            return name == "node_modules" ? .nodeModules : []
        }
        return markerFiles[name] ?? []
    }

    private static func mightMatch(first: UInt8, length: Int) -> Bool {
        length < 32 && lengthsByFirstByte[Int(first)] & (1 << UInt32(length)) != 0
    }

    /// For each first byte, a bit per name length that some marker has.
    private static let lengthsByFirstByte: [UInt32] = {
        var table = [UInt32](repeating: 0, count: 256)
        for name in Array(markerFiles.keys) + ["node_modules"] {
            let utf8 = Array(name.utf8)
            table[Int(utf8[0])] |= 1 << UInt32(utf8.count)
        }
        return table
    }()
}
