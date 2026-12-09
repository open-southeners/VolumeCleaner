# VolumeCleaner

See what fills your disks and clean the caches developer tools leave behind.

- **Size tree** of any volume or folder, heaviest entries first at every level (in the spirit of TreeSize).
- **Known locations** (npm, Yarn, pnpm, Bun, Composer, Homebrew, CocoaPods, pip, SwiftPM, Go, Cargo, Gradle,
  Maven, Docker, Apple's `container`, Xcode, simulators, Playwright and more) with their size on disk and two
  ways to clean each:
  - **Conservative** removes only what has not been used for a while (30 days by default).
  - **Full** removes everything that can be downloaded or rebuilt.

  Both show what they would free before you run them, and the numbers update when a cleanup finishes.
  Where a tool has its own command (`npm cache clean`, `brew cleanup`, `docker system prune`…) that command is
  used; plain deletion is the fallback.
- **Project dependencies**: the `node_modules`, `vendor`, `target`, `Pods`, `.build`, `.venv`… folders of the
  projects your scans found, emptied for projects you have not changed in a while (conservative) or for all of
  them (full). Folders git tracks are left alone, and each folder is checked again right before it is emptied.

The app needs macOS 14 or later. The engine has no Apple UI dependencies: `vclean` and the core tests also
build and pass on Linux (glibc, Swift 6.2). Windows is not supported yet.

## Layout

| Path | What |
| --- | --- |
| `Sources/VolumeCleanerCore` | Scanner, cleanup catalog and cleaner. Foundation and POSIX only. |
| `Sources/vclean` | Command-line tool on top of the core. |
| `App` | The SwiftUI app. |
| `Tests/VolumeCleanerCoreTests` | Tests of the core, run against temporary folders. |

## Build

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
xcodegen generate
```

```bash
xcodebuild -project VolumeCleaner.xcodeproj -scheme VolumeCleaner -derivedDataPath build build
```

Core tests and the CLI use SwiftPM:

```bash
swift test
```

```bash
swift run vclean targets
```

On Linux, for instance in the official Swift image with Apple's `container` (or Docker):

```bash
container run --rm -v "$PWD":/src -w /src swift:6.2 swift test --scratch-path /tmp/build
```

## Command line

```
vclean volumes                         mounted volumes with used and free space
vclean scan <path> [--depth N --top N] heaviest folders and files under a path
vclean projects <path> [--top N]       projects found under a path, biggest rebuildable folders first
vclean projects <path> --clean [--mode conservative|full] [--days N] [--dry-run] [--yes]
                                       empty the projects' dependency and build folders
vclean tips <path> [--days N] [--no-alternatives]
                                       settings and tools that would change how much space they take
vclean targets [--days N] [--all]      known caches: size, conservative and full estimates
vclean clean <id>… [--mode conservative|full] [--days N] [--dry-run] [--yes]
```

## Good to know

- **Full Disk Access.** Without it macOS asks before protected folders are read (the scan waits while a
  prompt is open) and Mail, Messages and the Trash cannot be measured. Grant it in System Settings › Privacy &
  Security › Full Disk Access.
- **Not sandboxed.** Scanning whole volumes and running tools needs unrestricted access. A sandboxed edition
  can reuse the core with `NoCommandRunner`, which makes every cleanup use its file-deletion fallback.
- **Sizes are space on disk**, hard links counted once. APFS clones are counted per copy, so a total can
  exceed what the volume reports as used.
- **"Unused"** is the latest of a file's access, modification and status-change times. File systems update
  access times lazily, so this errs towards keeping things.
- **Adding a location** is one entry in `Sources/VolumeCleanerCore/Catalog/CleanupCatalog.swift`. Tests check
  that no entry can delete outside the folders it declares or touch a protected folder.

## Credits

- **App icon:** the drive glyph was generated with OpenAI's GPT Image (through Codex) and composed in Apple's
  Icon Composer (`App/Resources/AppIcon.icon`).

## License

MIT. See [LICENSE](LICENSE).
