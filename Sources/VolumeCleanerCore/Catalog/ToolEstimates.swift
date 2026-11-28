import Foundation

/// Asks tools that manage their own storage how much a cleanup would free.
/// Every function returns `nil` when the tool is missing, not running, or
/// answers in a form that is not understood.
enum ToolEstimates {
    /// Unused images, stopped containers and build cache, as Docker reports
    /// them. Volumes are left out because no cleanup here removes them.
    static func dockerReclaimable(_ context: CleanupContext) async -> Int64? {
        guard let output = await output(of: "docker", ["system", "df", "--format", "{{json .}}"], context) else { return nil }
        struct Row: Decodable {
            let kind: String
            let reclaimable: String
            enum CodingKeys: String, CodingKey {
                case kind = "Type"
                case reclaimable = "Reclaimable"
            }
        }
        let rows = output.split(separator: "\n").compactMap {
            try? JSONDecoder().decode(Row.self, from: Data($0.utf8))
        }
        guard !rows.isEmpty else { return nil }
        return rows
            .filter { $0.kind != "Local Volumes" }
            .compactMap { parseSize($0.reclaimable, base: 1000) }
            .reduce(0, +)
    }

    /// Stopped containers and unused images of Apple's `container` tool.
    static func appleContainerReclaimable(_ context: CleanupContext) async -> Int64? {
        guard let output = await output(of: "container", ["system", "df", "--format", "json"], context) else { return nil }
        struct Usage: Decodable {
            let reclaimable: Int64
        }
        struct Report: Decodable {
            let containers: Usage
            let images: Usage
        }
        guard let report = try? JSONDecoder().decode(Report.self, from: Data(output.utf8)) else { return nil }
        return report.containers.reclaimable + report.images.reclaimable
    }

    /// What `brew cleanup` says it would free, with the given extra arguments.
    static func homebrewCleanup(_ arguments: [String]) -> @Sendable (CleanupContext) async -> Int64? {
        { context in
            guard let output = await output(of: "brew", ["cleanup", "--dry-run"] + arguments, context) else { return nil }
            // "==> This operation would free approximately 1.3GB of disk space."
            guard let line = output.split(separator: "\n").last(where: { $0.contains("would free approximately") }),
                  let word = line.split(separator: " ").first(where: { $0.first?.isNumber == true })
            else {
                // Nothing to remove prints no summary line at all.
                return 0
            }
            return parseSize(String(word), base: 1024)
        }
    }

    /// Reads a human-readable size such as `1.2GB`, `512 MB (40%)` or `0B`.
    static func parseSize(_ text: String, base: Double) -> Int64? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let number = trimmed.prefix { $0.isNumber || $0 == "." }
        guard let value = Double(number) else { return nil }
        let unit = trimmed.dropFirst(number.count)
            .drop { $0 == " " }
            .prefix { $0.isLetter }
            .uppercased()
        let exponent: Double
        switch unit.first {
        case "K": exponent = 1
        case "M": exponent = 2
        case "G": exponent = 3
        case "T": exponent = 4
        case "B", nil: exponent = 0
        default: return nil
        }
        return Int64(value * pow(base, exponent))
    }

    private static func output(of tool: String, _ arguments: [String], _ context: CleanupContext) async -> String? {
        guard let executable = await context.runner.locate(tool) else { return nil }
        let result = await context.runner.run(executable, arguments: arguments, timeout: .seconds(30))
        return result.succeeded ? result.standardOutput : nil
    }
}
