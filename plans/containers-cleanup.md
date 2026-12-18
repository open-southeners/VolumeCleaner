# Containers cleanup: Docker, Podman and Apple's `container`

Show what each container runtime holds that nothing uses, item by item, and clean only that.
Today Docker and Apple's `container` are in the catalog as fixed `prune` commands with one
total, and their "Conservative" estimate reads "Size unknown". Podman isn't supported.

## Decisions (2026-12-18)

- **Minimum macOS goes to 15** (from 14). The app and `Package.swift` move together.
- **"Conservative" is renamed "Unused"** where users see it; "Full" stays. See *Renaming*.
- **Docker, Podman and Apple's runtime are read through their CLIs** (`--format json`), in a new
  shared package that ContainerApp can use too. Apple's XPC library is not used for now (see
  *XPC, for later*).
- **Volumes are never chosen by either preset.** The user picks them one by one: they hold data,
  not caches.
- **Nothing is ever removed with `--force`.** If an item started being used after it was listed,
  the runtime refuses and the report shows that step as skipped.

## Shared package: `ContainerEngines` (name proposed)

Own repository (`swift-container-engines`), MIT, Foundation only, builds on macOS 15+ and Linux.
VolumeCleaner and ContainerApp pin it in `Package.resolved` through their `update-packages.sh`.

- **Models:** container, image, volume, build cache item, each with id, name, size, dates and the
  containers that use it. A runtime is `docker`, `podman` or `appleContainer`.
- **Readers**, one per runtime, given a command runner by the app (VolumeCleaner's
  `CommandRunning`, ContainerApp's `ProcessRunner`):
  - Docker and Podman: `ps -a`, `image ls`, `volume ls`, `system df -v`, `inspect`, all as JSON.
    One parser, with small differences handled per runtime.
  - Apple: `container list --all`, `image list`, `volume list`, `system df`, all `--format json`.
  - JSON fields it doesn't know are ignored. When a field it needs is missing, the runtime is
    reported as not understood rather than guessed at.
- **Unused rules**, over the models (the same rules ContainerApp's `PrunePreview` uses):
  - stopped containers
  - dangling (untagged) images, and images no container uses (stopped ones included)
  - build cache
  - volumes no container uses; a volume only stopped containers use `requires` those containers
    to be deleted first, and drops out when they aren't
  - an image's size counts only the layers no other image shares
- **Not running:** a CLI that is installed but whose daemon or VM is off gives a "not running"
  state, never an error or a size of zero. Nothing starts a daemon or VM.
- **Tests:** saved CLI output per runtime and per CLI version, running and not running.

## VolumeCleaner

### Unused (was Conservative) for containers

Each item has a "last used" date; the preset takes unused items older than the unused limit
(30 days by default):

| Item | Last used |
| --- | --- |
| Docker/Podman stopped container | `State.FinishedAt` from `inspect` |
| Docker/Podman image | `Metadata.LastTagTime` (when it was pulled or tagged here), not `Created`, which is when it was built upstream |
| Docker/Podman build cache | `LastUsedAt` from `system df -v` |
| Apple stopped container | last change inside its folder in the runtime's data folder |
| Apple image | when its content arrived in the content store (to verify) |
| Dangling image (any runtime) | always included, whatever its date |

**Full** takes every unused item except volumes. Both estimates are the sum of the chosen
items' sizes, so "Size unknown" goes away whenever the runtime is running.

### Sizes

- Docker/Podman: from `system df -v`; images by their unshared size.
- Apple containers: the space their folder takes on disk. Apple volumes: the space their
  `volume.img` takes on disk, not `sizeInBytes`, which is the size it was created with (512 GB
  sparse files exist here). Apple images: `system df` total when per-image sizes aren't given.

### Catalog changes

- The static `docker` and `apple-container` entries become targets built from the package's
  inventory, like `ProjectDependencies.target`. A new `podman` target joins them.
- Removal runs one command per item (`docker rm`, `docker image rm`, `docker volume rm`,
  `docker builder prune --filter id=…`, and the Podman and `container` equivalents), in the
  order containers, volumes, images.
- Disk locations shown "On disk": Docker Desktop, OrbStack and Colima for `docker` (the one for
  the active `docker context`); the Podman machine under `~/.local/share/containers/podman/machine/`;
  Apple's data folder. Today's Docker row reads 7.5 MB because it only knows Docker Desktop's.
- `ToolEstimates.dockerReclaimable` and `appleContainerReclaimable` go away.

### App

- The Containers section lists each runtime with its unused items grouped by kind, with
  checkboxes, size, last used and "used by", like the project dependencies list. The Unused and
  Full buttons pick presets.
- A runtime that isn't running says so, with nothing to clean.
- Explain that Docker Desktop's, Podman's and Apple's disk images may not shrink on the Mac
  right after a clean: the report's freed space comes from the runtime's own numbers.

### `vclean`

- `vclean containers [--runtime docker|podman|apple-container] [--json]` lists unused items.
- `vclean clean docker|podman|apple-container --mode unused|full [--dry-run]` works on the same
  targets.

### Renaming Conservative to Unused

"Obsolete" would suggest the content is outdated, which a package cache unused for 30 days isn't;
"Unused" says what the mode actually checks, and matches the Settings text.

- Button and summary: "Unused", with the help text "Not used in the last N days".
- Settings: "Unused cleanup" and "Unused after N days".
- `vclean`: `--mode unused`, with `conservative` still accepted so existing scripts keep working;
  the `targets` column reads `UNUSED`.
- README and screenshots.
- The internal `CleanupMode.conservative` name stays: nothing stores it, and renaming it would only
  churn code.

### Tips (CLI and file sizes only)

- **Same images in two runtimes:** image digests that appear in more than one runtime, with the
  space stored twice.
- **A runtime you no longer use:** a large disk image unchanged for months (for example Docker
  Desktop's), pointing to ContainerApp's planned migration for people moving to Apple's runtime.
- **Space a clean doesn't give back:** a disk image's size on the Mac against what the runtime
  says it uses.

## ContainerApp (later, separate work)

Builds its Docker and Podman migration on the same package, adding what migration needs:
full `inspect` to recreate containers, `image save` to bring images over, and copying volume data.
It can later turn its XPC data into the package's models and drop its own copy of the unused
rules. Its `docker` shim is a shell function, so VolumeCleaner (which looks for real
executables) never takes it for Docker; a test keeps it that way.

## XPC, for later

Checked 2026-12-18 with a throwaway package on `ContainerAPIClient` 1.7.1, macOS 15, Swift 6.4:
`swift build` works for Apple silicon and Intel and reached the local service. Costs: 34 packages
and about 65 MB for a program that only calls the service once, and the library has to keep pace
with the installed `container` version.

The only cleanup it adds is removing unpacked copies of platforms the Mac doesn't run, which the
CLI can't do (ContainerApp's "Other platforms"). If that is wanted, add it as a separate
macOS-only product of the package that only the app links, so `vclean` and Linux stay light.

## Verified and still to verify

- Verified on `container` 1.7.1: `image list`, `list --all` and `volume list` give JSON with
  creation dates, image references and volume `source` paths; `image prune` only has `--all`.
- To verify: Podman's JSON (not installed here), Docker's `system df -v` and `inspect` with
  Docker running, Docker's `LastTagTime` after a pull, and the best "last used" date for Apple
  images.

## Order

1. Rename Conservative to Unused (small, independent).
2. Package: models, readers, unused rules, tests.
3. VolumeCleaner: macOS 15, containers targets, app list, `vclean`, README.
4. Tips.
5. ContainerApp's migration, in its own repository.

Release note for the pull request (not `CHANGELOG.md`): Docker, Podman and Apple's `container`
now show each unused container, image, build cache and volume with its size, and clean only what
you pick; "Conservative" is now called "Unused".
