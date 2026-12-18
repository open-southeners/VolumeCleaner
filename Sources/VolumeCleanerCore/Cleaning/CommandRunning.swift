import Foundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

public struct CommandResult: Sendable, Equatable {
    /// Exit status; `-1` when the command could not be started or timed out.
    public var exitCode: Int32
    public var standardOutput: String
    public var standardError: String

    public init(exitCode: Int32, standardOutput: String = "", standardError: String = "") {
        self.exitCode = exitCode
        self.standardOutput = standardOutput
        self.standardError = standardError
    }

    public var succeeded: Bool { exitCode == 0 }

    /// Both streams, for showing to the user.
    public var combinedOutput: String {
        [standardOutput, standardError]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}

/// Finds and runs the external tools a cleanup relies on. An edition that may
/// not launch other programs (a sandboxed build) can supply a runner that finds
/// nothing, which makes every plan use its file-deletion fallback.
public protocol CommandRunning: Sendable {
    /// Absolute path of `tool`, or `nil` when it is not installed.
    func locate(_ tool: String) async -> String?
    func run(_ executable: String, arguments: [String], timeout: Duration) async -> CommandResult
}

/// A runner for environments where launching tools is not possible or wanted.
public struct NoCommandRunner: CommandRunning {
    public init() {}
    public func locate(_ tool: String) async -> String? { nil }
    public func run(_ executable: String, arguments: [String], timeout: Duration) async -> CommandResult {
        CommandResult(exitCode: -1, standardError: localized("Running external tools is disabled."))
    }
}

/// Runs tools as child processes with the user's shell `PATH`.
public final class ProcessCommandRunner: CommandRunning {
    public static let shared = ProcessCommandRunner()

    private let environment = ShellEnvironment()

    public init() {}

    public func locate(_ tool: String) async -> String? {
        if tool.hasPrefix("/") {
            return FileManager.default.isExecutableFile(atPath: tool) ? tool : nil
        }
        for directory in await environment.searchPath() {
            let candidate = PathUtilities.join(directory, tool)
            if FileManager.default.isExecutableFile(atPath: candidate) { return candidate }
        }
        return nil
    }

    public func run(_ executable: String, arguments: [String], timeout: Duration) async -> CommandResult {
        var variables = ProcessInfo.processInfo.environment
        // Tools such as npm are scripts that need their interpreter on PATH.
        variables["PATH"] = await environment.searchPath().joined(separator: ":")
        variables["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        return await Subprocess.run(executable, arguments: arguments, environment: variables, timeout: timeout)
    }
}

/// Works out where the user's tools live. Apps launched from Finder get a bare
/// `PATH`, so the login shell is asked for the real one (which is where version
/// managers like fnm or nvm add themselves) and common install locations are
/// added as a safety net.
actor ShellEnvironment {
    private var lookup: Task<[String], Never>?

    func searchPath() async -> [String] {
        if let lookup { return await lookup.value }
        let task = Task { await Self.resolveSearchPath() }
        lookup = task
        return await task.value
    }

    private static func resolveSearchPath() async -> [String] {
        let home = NSHomeDirectory()
        var directories = await loginShellPath()
        directories += (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        directories += [
            "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin",
            "\(home)/.bun/bin", "\(home)/.cargo/bin", "\(home)/go/bin", "\(home)/.docker/bin",
            "\(home)/.local/bin", "\(home)/Library/pnpm", "\(home)/.volta/bin",
            "\(home)/.composer/vendor/bin", "\(home)/Library/Application Support/Herd/bin",
        ]
        var seen = Set<String>()
        return directories.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    private static func loginShellPath() async -> [String] {
        #if os(Windows)
        return []
        #else
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/sh"
        let marker = "__VOLUMECLEANER_PATH__"
        let result = await Subprocess.run(
            shell,
            arguments: ["-l", "-i", "-c", "printf '\(marker)%s\(marker)' \"$PATH\""],
            environment: nil,
            timeout: .seconds(8)
        )
        let parts = result.standardOutput.components(separatedBy: marker)
        guard parts.count >= 3 else { return [] }
        return parts[1].split(separator: ":").map(String.init)
        #endif
    }
}

/// Runs one child process to completion without blocking a thread.
enum Subprocess {
    /// `Process` is not `Sendable`; this box only exposes the one operation
    /// that is safe from another thread.
    private final class Handle: @unchecked Sendable {
        let process = Process()

        func forceStop() {
            guard process.isRunning else { return }
            #if os(Windows)
            process.terminate()
            #else
            // SIGKILL rather than terminate(): interactive shells ignore SIGTERM.
            kill(process.processIdentifier, SIGKILL)
            #endif
        }
    }

    static func run(
        _ executable: String, arguments: [String], environment: [String: String]?, timeout: Duration
    ) async -> CommandResult {
        // Output goes to files instead of pipes: a pipe that nobody drains
        // stalls the child once it fills up.
        let scratch = FileManager.default.temporaryDirectory
        let outputURL = scratch.appendingPathComponent("volumecleaner-\(UUID().uuidString).out")
        let errorURL = scratch.appendingPathComponent("volumecleaner-\(UUID().uuidString).err")
        defer {
            try? FileManager.default.removeItem(at: outputURL)
            try? FileManager.default.removeItem(at: errorURL)
        }
        _ = FileManager.default.createFile(atPath: outputURL.path, contents: nil)
        _ = FileManager.default.createFile(atPath: errorURL.path, contents: nil)
        guard let output = try? FileHandle(forWritingTo: outputURL),
              let error = try? FileHandle(forWritingTo: errorURL)
        else {
            return CommandResult(exitCode: -1, standardError: localized("Could not capture the command's output."))
        }
        defer {
            try? output.close()
            try? error.close()
        }

        let handle = Handle()
        handle.process.executableURL = URL(fileURLWithPath: executable)
        handle.process.arguments = arguments
        if let environment { handle.process.environment = environment }
        handle.process.standardInput = FileHandle.nullDevice
        handle.process.standardOutput = output
        handle.process.standardError = error

        let timedOut = Locked(false)
        let watchdog = Task {
            try await Task.sleep(for: timeout)
            timedOut.withLock { $0 = true }
            handle.forceStop()
        }
        defer { watchdog.cancel() }

        let status: Int32? = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                handle.process.terminationHandler = { finished in
                    continuation.resume(returning: finished.terminationStatus)
                }
                do {
                    try handle.process.run()
                } catch {
                    handle.process.terminationHandler = nil
                    continuation.resume(returning: nil)
                }
            }
        } onCancel: {
            handle.forceStop()
        }

        let standardOutput = (try? String(contentsOf: outputURL, encoding: .utf8)) ?? ""
        var standardError = (try? String(contentsOf: errorURL, encoding: .utf8)) ?? ""
        guard let status else {
            return CommandResult(exitCode: -1, standardError: localized("Could not start \(executable)."))
        }
        if timedOut.withLock({ $0 }) {
            standardError += "\n" + localized("Stopped after \(timeout.components.seconds) seconds without finishing.")
            return CommandResult(exitCode: -1, standardOutput: standardOutput, standardError: standardError)
        }
        return CommandResult(exitCode: status, standardOutput: standardOutput, standardError: standardError)
    }
}
