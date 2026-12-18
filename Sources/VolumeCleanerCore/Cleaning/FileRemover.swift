import Foundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

public enum DeletionError: Error, Equatable, CustomStringConvertible {
    case protectedPath(String)

    public var description: String {
        switch self {
        case .protectedPath(let path): localized("Refusing to delete protected location \(path)")
        }
    }
}

/// Permanent deletion, with a last line of defence against deleting something
/// that is not a cache: whatever a catalog entry says, these locations and
/// anything above them are never removed or emptied.
public enum FileRemover {
    /// Throws when `path` is a location that must never be deleted or emptied.
    public static func validate(_ path: String, home: String) throws {
        let target = normalized(path)
        let home = normalized(home)
        let components = target.split(separator: "/")

        let personalFolders = ["Library", "Documents", "Desktop", "Downloads", "Pictures", "Movies", "Music", "Applications"]
        var protected: Set<String> = [home, home + "/Library/Application Support", home + "/Library/Caches"]
        protected.formUnion(personalFolders.map { home + "/" + $0 })

        let isAncestorOfHome = home.hasPrefix(target == "/" ? "/" : target + "/")
        guard target.hasPrefix("/"), components.count >= 2, !isAncestorOfHome, !protected.contains(target) else {
            throw DeletionError.protectedPath(path)
        }
    }

    /// Why the contents of the project folder at `path` must not be deleted
    /// right now, or `nil` when they may. The folder must be a real folder
    /// (not a symbolic link), not a protected location, and its parent must
    /// still hold the project files that make it rebuildable.
    static func rebuildableProblem(_ path: String, home: String) -> String? {
        do {
            try validate(path, home: home)
        } catch {
            return "\(error)"
        }
        switch EntryStat.of(path)?.kind {
        case nil:
            return localized("Not found")
        case .symlink:
            return localized("It is a symbolic link now, not a folder")
        case .directory:
            break
        default:
            return localized("It is not a folder")
        }
        guard ProjectRules.rebuildableEcosystem(at: path) != nil else {
            return localized("The project files next to it that make it rebuildable are gone")
        }
        return nil
    }

    /// Deletes a file or a whole folder. Returns a description of the failure,
    /// or `nil` on success (including when there was nothing to delete).
    static func remove(_ path: String) -> String? {
        guard EntryStat.of(path) != nil else { return nil }
        do {
            try FileManager.default.removeItem(atPath: path)
            return nil
        } catch {
            // Some tools (Go modules) write their caches read-only.
            makeWritable(path)
            do {
                try FileManager.default.removeItem(atPath: path)
                return nil
            } catch {
                return "\(path): \(error.localizedDescription)"
            }
        }
    }

    /// Deletes everything inside `directory` but keeps the directory itself and
    /// the entries directly inside it named in `kept`.
    static func removeContents(of directory: String, except kept: Set<String> = []) -> [String] {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory) else { return [] }
        return names.filter { !kept.contains($0) }.compactMap { remove(PathUtilities.join(directory, $0)) }
    }

    private static func makeWritable(_ path: String) {
        guard let walker = FileTreeWalker(root: path) else { return }
        while let entry = walker.next() {
            if case .enterDirectory = entry.visit { chmod(entry.path, 0o755) }
        }
    }

    private static func normalized(_ path: String) -> String {
        var result = (path as NSString).standardizingPath
        while result.count > 1, result.hasSuffix("/") { result.removeLast() }
        return result
    }
}
