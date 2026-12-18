/// The well-known locations VolumeCleaner can clean.
///
/// Each entry answers three questions: where the data lives, how to remove all
/// of it, and how to remove only what has gone unused. Where the owning tool
/// has a command for that, the command is preferred and plain deletion is the
/// fallback; nothing here touches data that cannot be downloaded or rebuilt,
/// with the exceptions spelled out in each entry's `effect`.
public enum CleanupCatalog {
    public static let all: [CleanupTarget] = packageManagers + buildTools + containers + xcode + browsers + system

    public static func target(withID id: String) -> CleanupTarget? {
        all.first { $0.id == id }
    }

    // MARK: - Building blocks

    /// A cache made of independent files: full empties it, conservative drops
    /// the files that have not been used for a while.
    private static func fileCache(
        id: String, name: String, category: CleanupCategory, ecosystem: Ecosystem?, summary: String,
        tool: String? = nil, paths: [String], fullCommand: ToolCommand? = nil, unit: UnusedUnit = .files
    ) -> CleanupTarget {
        let emptyAll = paths.map { FileOperation.removeContents($0) }
        let fullSteps: [CleanupStep] = if let fullCommand {
            [.run(fullCommand, otherwise: emptyAll)]
        } else {
            emptyAll.map(CleanupStep.files)
        }
        return CleanupTarget(
            id: id, name: name, category: category, ecosystem: ecosystem, summary: summary, tool: tool, paths: paths,
            full: CleanupPlan(fullSteps, effect: localized("Removes everything; it is downloaded or rebuilt when next needed.")),
            conservative: CleanupPlan(
                paths.map { .files(.removeUnused($0, unit)) },
                effect: localized("Removes only what has not been used recently.")
            )
        )
    }

    // MARK: - Package managers

    private static let packageManagers: [CleanupTarget] = [
        CleanupTarget(
            id: "npm", name: "npm", category: .packageManagers, ecosystem: .node,
            summary: localized("Downloaded packages, npx installs and logs."),
            tool: "npm",
            paths: ["~/.npm/_cacache", "~/.npm/_npx", "~/.npm/_logs"],
            full: CleanupPlan(
                [
                    .run(ToolCommand("npm", "cache", "clean", "--force"), otherwise: [.removeContents("~/.npm/_cacache")]),
                    .files(.removeContents("~/.npm/_npx")),
                    .files(.removeContents("~/.npm/_logs")),
                ],
                effect: localized("Removes every cached package; npm downloads them again on the next install.")
            ),
            conservative: CleanupPlan(
                [
                    .files(.removeUnused("~/.npm/_cacache", .files)),
                    .files(.removeUnused("~/.npm/_npx", .items(depth: 1))),
                    .files(.removeUnused("~/.npm/_logs", .files)),
                    // Lets npm drop index entries whose content is gone.
                    .run(ToolCommand("npm", "cache", "verify")),
                ],
                effect: localized("Removes cached packages, npx installs and logs that have not been used recently.")
            )
        ),
        fileCache(
            id: "yarn", name: "Yarn", category: .packageManagers, ecosystem: .node,
            summary: localized("Downloaded packages of Yarn Classic and Yarn Berry."),
            tool: "yarn",
            paths: ["~/Library/Caches/Yarn", "~/.yarn/berry/cache"]
        ),
        CleanupTarget(
            id: "pnpm", name: "pnpm", category: .packageManagers, ecosystem: .node,
            summary: localized("The shared package store that projects link their dependencies from."),
            tool: "pnpm",
            paths: ["~/Library/pnpm/store"],
            full: CleanupPlan(
                [.files(.removeContents("~/Library/pnpm/store"))],
                effect: localized("Removes the whole store. Installed projects keep working; packages are downloaded again on the next install.")
            ),
            conservative: CleanupPlan(
                [.run(ToolCommand("pnpm", "store", "prune"))],
                effect: localized("Removes packages no project on this Mac refers to any more.")
            )
        ),
        // With Bun's global store (`globalStore = true`) every project's
        // node_modules links into `links/`. `bun pm cache rm` deletes it and
        // breaks those projects until they are installed again, so this entry
        // deletes files itself and never touches `links/`.
        CleanupTarget(
            id: "bun", name: "Bun", category: .packageManagers, ecosystem: .node,
            summary: localized("Downloaded packages. The shared store that projects link their dependencies to is kept."),
            tool: "bun",
            paths: ["~/.bun/install/cache"],
            full: CleanupPlan(
                [.files(.removeContents("~/.bun/install/cache", except: ["links"]))],
                effect: localized("Removes every downloaded package; Bun downloads them again on the next install. The shared store projects link to is kept, so installed projects keep working.")
            ),
            conservative: CleanupPlan(
                [.files(.removeUnused("~/.bun/install/cache", .items(depth: 1), except: ["links"]))],
                effect: localized("Removes downloaded packages that have not been used recently. The shared store projects link to is kept.")
            )
        ),
        fileCache(
            id: "composer", name: "Composer", category: .packageManagers, ecosystem: .php,
            summary: localized("Downloaded PHP packages and repository metadata."),
            tool: "composer",
            paths: ["~/Library/Caches/composer", "~/.composer/cache", "~/.cache/composer"],
            fullCommand: ToolCommand("composer", "clear-cache")
        ),
        CleanupTarget(
            id: "homebrew", name: "Homebrew", category: .packageManagers, ecosystem: nil,
            summary: localized("Downloaded installers and old versions of installed formulae."),
            tool: "brew",
            paths: ["~/Library/Caches/Homebrew"],
            full: CleanupPlan(
                [.run(ToolCommand("brew", "cleanup", "--prune=all", "-s"), otherwise: [.removeContents("~/Library/Caches/Homebrew")])],
                effect: localized("Removes all downloads and every outdated version of installed formulae."),
                estimate: ToolEstimates.homebrewCleanup(["--prune=all", "-s"])
            ),
            conservative: CleanupPlan(
                [.run(ToolCommand("brew", "cleanup"))],
                effect: localized("Removes outdated versions and downloads older than Homebrew's own limit (120 days)."),
                estimate: ToolEstimates.homebrewCleanup([])
            )
        ),
        fileCache(
            id: "cocoapods", name: "CocoaPods", category: .packageManagers, ecosystem: .apple,
            summary: localized("Downloaded pods and spec repositories' cache."),
            tool: "pod",
            paths: ["~/Library/Caches/CocoaPods"],
            fullCommand: ToolCommand("pod", "cache", "clean", "--all"),
            // Pods/<kind>/<name>/<version>: a pod version is all or nothing.
            unit: .items(depth: 4)
        ),
        fileCache(
            id: "pip", name: "pip", category: .packageManagers, ecosystem: .python,
            summary: localized("Downloaded and built Python packages."),
            tool: "pip3",
            paths: ["~/Library/Caches/pip"]
        ),
    ]

    // MARK: - Languages & build tools

    private static let buildTools: [CleanupTarget] = [
        fileCache(
            id: "swiftpm", name: "Swift Package Manager", category: .buildTools, ecosystem: .apple,
            summary: localized("Cloned package repositories and downloaded binary artifacts."),
            paths: ["~/Library/Caches/org.swift.swiftpm"],
            unit: .items(depth: 2)
        ),
        fileCache(
            id: "go-build", name: localized("Go build cache"), category: .buildTools, ecosystem: .go,
            summary: localized("Compiled packages and test results."),
            tool: "go",
            paths: ["~/Library/Caches/go-build"],
            fullCommand: ToolCommand("go", "clean", "-cache")
        ),
        CleanupTarget(
            id: "go-modules", name: localized("Go modules"), category: .buildTools, ecosystem: .go,
            summary: localized("Downloaded module archives and their unpacked sources."),
            tool: "go",
            paths: ["~/go/pkg/mod"],
            full: CleanupPlan(
                [.run(ToolCommand("go", "clean", "-modcache"), otherwise: [.removeContents("~/go/pkg/mod")])],
                effect: localized("Removes every downloaded module; Go fetches them again on the next build.")
            ),
            conservative: CleanupPlan(
                [.files(.removeUnused("~/go/pkg/mod/cache/download", .files))],
                effect: localized("Removes downloaded module archives that have not been used recently; unpacked modules stay.")
            )
        ),
        CleanupTarget(
            id: "cargo", name: "Cargo", category: .buildTools, ecosystem: .rust,
            summary: localized("Downloaded crates, their unpacked sources and git dependencies."),
            tool: "cargo",
            paths: ["~/.cargo/registry", "~/.cargo/git"],
            full: CleanupPlan(
                [.files(.removeContents("~/.cargo/registry")), .files(.removeContents("~/.cargo/git"))],
                effect: localized("Removes the registry index, every downloaded crate and all git checkouts; Cargo fetches them again on the next build.")
            ),
            conservative: CleanupPlan(
                [
                    .files(.removeUnused("~/.cargo/registry/cache", .files)),
                    .files(.removeUnused("~/.cargo/registry/src", .items(depth: 2))),
                    .files(.removeUnused("~/.cargo/git/checkouts", .items(depth: 2))),
                ],
                effect: localized("Removes crates and git checkouts that have not been used recently.")
            )
        ),
        fileCache(
            id: "gradle", name: "Gradle", category: .buildTools, ecosystem: .jvm,
            summary: localized("Downloaded dependencies, build caches and Gradle distributions."),
            tool: "gradle",
            paths: ["~/.gradle/caches", "~/.gradle/wrapper/dists"],
            unit: .items(depth: 1)
        ),
        fileCache(
            id: "maven", name: "Maven", category: .buildTools, ecosystem: .jvm,
            summary: localized("The local repository of downloaded artifacts."),
            tool: "mvn",
            paths: ["~/.m2/repository"]
        ),
    ]

    // MARK: - Containers

    private static let containers: [CleanupTarget] = [
        CleanupTarget(
            id: "docker", name: "Docker", category: .containers, ecosystem: .containers,
            summary: localized("Images, containers and build cache inside Docker Desktop's disk image."),
            tool: "docker",
            paths: ["~/Library/Containers/com.docker.docker/Data/vms/0/data"],
            full: CleanupPlan(
                [
                    .run(ToolCommand("docker", "system", "prune", "--all", "--force")),
                    .run(ToolCommand("docker", "builder", "prune", "--all", "--force")),
                ],
                effect: localized("Removes stopped containers, every image no container is using and all build cache. Volumes are kept. Docker must be running."),
                estimate: ToolEstimates.dockerReclaimable
            ),
            conservative: CleanupPlan(
                [
                    .run(ToolCommand("docker", "system", "prune", "--force", "--filter", "until={unusedHours}h")),
                    .run(ToolCommand("docker", "builder", "prune", "--force", "--filter", "until={unusedHours}h")),
                ],
                effect: localized("Removes stopped containers, untagged images and build cache older than the unused limit. Docker must be running.")
            )
        ),
        CleanupTarget(
            id: "apple-container", name: localized("Container (Apple)"), category: .containers, ecosystem: .containers,
            summary: localized("Images, containers and snapshots of Apple's container tool."),
            tool: "container",
            paths: ["~/Library/Application Support/com.apple.container"],
            full: CleanupPlan(
                [
                    .run(ToolCommand("container", "prune")),
                    .run(ToolCommand("container", "image", "prune", "--all")),
                ],
                effect: localized("Removes all stopped containers and every image no container is using. Volumes are kept."),
                estimate: ToolEstimates.appleContainerReclaimable
            ),
            conservative: CleanupPlan(
                [.run(ToolCommand("container", "image", "prune"))],
                effect: localized("Removes only dangling images (untagged leftovers of builds and pulls).")
            )
        ),
    ]

    // MARK: - Xcode & simulators

    private static let xcode: [CleanupTarget] = [
        fileCache(
            id: "xcode-derived-data", name: "Xcode DerivedData", category: .xcode, ecosystem: .apple,
            summary: localized("Build products and indexes, one folder per project."),
            paths: ["~/Library/Developer/Xcode/DerivedData"],
            unit: .items(depth: 1)
        ),
        fileCache(
            id: "xcode-device-support", name: localized("Device support files"), category: .xcode, ecosystem: .apple,
            summary: localized("Debug symbols copied from each OS version of the devices you connected."),
            paths: [
                "~/Library/Developer/Xcode/iOS DeviceSupport",
                "~/Library/Developer/Xcode/watchOS DeviceSupport",
                "~/Library/Developer/Xcode/tvOS DeviceSupport",
                "~/Library/Developer/Xcode/visionOS DeviceSupport",
            ],
            unit: .items(depth: 1)
        ),
        fileCache(
            id: "simulator-caches", name: localized("Simulator caches"), category: .xcode, ecosystem: .apple,
            summary: localized("Shared caches of the iOS, watchOS, tvOS and visionOS simulators."),
            paths: ["~/Library/Developer/CoreSimulator/Caches"]
        ),
        CleanupTarget(
            id: "simulator-devices", name: localized("Simulator devices"), category: .xcode, ecosystem: .apple,
            summary: localized("The simulated devices with the apps and data installed on them."),
            tool: "xcrun",
            paths: ["~/Library/Developer/CoreSimulator/Devices"],
            full: CleanupPlan(
                [
                    .run(ToolCommand("xcrun", "simctl", "shutdown", "all")),
                    .run(ToolCommand("xcrun", "simctl", "erase", "all")),
                ],
                effect: localized("Resets every simulator to factory state: the devices stay, the apps and data on them are erased.")
            ),
            conservative: CleanupPlan(
                [.run(ToolCommand("xcrun", "simctl", "delete", "unavailable"))],
                effect: localized("Deletes simulators whose OS version is no longer installed.")
            )
        ),
    ]

    // MARK: - Browser test runtimes

    private static let browsers: [CleanupTarget] = [
        fileCache(
            id: "playwright", name: localized("Playwright browsers"), category: .browsers, ecosystem: .node,
            summary: localized("Browser builds downloaded by Playwright."),
            paths: ["~/Library/Caches/ms-playwright"],
            unit: .items(depth: 1)
        ),
        fileCache(
            id: "puppeteer", name: localized("Puppeteer browsers"), category: .browsers, ecosystem: .node,
            summary: localized("Browser builds downloaded by Puppeteer."),
            paths: ["~/.cache/puppeteer"],
            unit: .items(depth: 2)
        ),
        fileCache(
            id: "cypress", name: "Cypress", category: .browsers, ecosystem: .node,
            summary: localized("Downloaded versions of the Cypress app."),
            paths: ["~/Library/Caches/Cypress"],
            unit: .items(depth: 1)
        ),
    ]

    // MARK: - System

    private static let system: [CleanupTarget] = [
        CleanupTarget(
            id: "user-logs", name: localized("App logs"), category: .system, ecosystem: nil,
            summary: localized("Log files and crash reports apps wrote for your account."),
            paths: ["~/Library/Logs"],
            full: CleanupPlan([.files(.removeContents("~/Library/Logs"))], effect: localized("Removes every log file and crash report.")),
            conservative: CleanupPlan(
                [.files(.removeUnused("~/Library/Logs", .files))],
                effect: localized("Removes logs that have not been written to recently.")
            )
        ),
        CleanupTarget(
            id: "trash", name: localized("Trash"), category: .system, ecosystem: nil,
            summary: localized("Items you moved to the Trash. Needs Full Disk Access to be measured."),
            paths: ["~/.Trash"],
            full: CleanupPlan([.files(.removeContents("~/.Trash"))], effect: localized("Empties the Trash for good.")),
            conservative: CleanupPlan(
                [.files(.removeUnused("~/.Trash", .items(depth: 1)))],
                effect: localized("Permanently removes items that have been in the Trash longer than the unused limit.")
            )
        ),
    ]
}
