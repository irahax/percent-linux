# Percent Linux

**Astraea 0.1** — *Patience is a virtue.*

Percent is a Debian 13-based Linux distribution project. Astraea is the first reproducible bootstrap milestone: a minimal Debian root filesystem customized with Percent identity, package metadata, and build tooling.

## Project status

This repository provides a reproducible Debian-based root-filesystem bootstrap. It is **not yet a bootable ISO** and does not claim a production-ready installer, desktop, package manager, transactional updater, or rollback implementation.

## Base system layers

The base package selection is split into two explicit manifests:

- `config/packages.debian-base`: Debian-supplied foundation packages and the temporary Debian kernel fallback.
- `config/packages.percent-base`: packages built and maintained by Percent. This manifest intentionally contains no installable packages until those packages exist and are tested.

The rootfs builder installs the Debian foundation first, then installs Percent-owned packages when the second manifest contains entries. This keeps upstream components distinct from Percent integration without pretending planned tools are already implemented.

## Design

- Base: Debian 13 (Trixie), built with debootstrap.
- Application versions: independently selected per application through the planned Aqua package manager; Percent does not impose a single distribution-wide package cadence.
- System updates: intended to be explicit, reviewable transactions that do not require reinstalling the OS.
- Recovery: native system generations and rollback are architectural goals; Btrfs is the preferred initial snapshot backend, with storage-aware retention and garbage collection required.
- Package ecosystem: Debian packages, Aqua, and PUR recipes (separate repository).
- Desktop: %Shell, a Percent-owned shell being designed and implemented from scratch, with compositor-specific adapters.

Percent follows a hybrid release model: the platform is delivered through named Percent releases on a curated Debian foundation, while application versions and update policies remain independently selectable through Aqua. A Percent release does not force every application onto the same upstream version or update cadence.

## Documentation

- [Base System](docs/BASE-SYSTEM.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Release and versioning policy](docs/RELEASE-AND-VERSIONING.md)
- [Aqua per-application version policy](docs/AQUA-VERSION-POLICY.md)
- [System updates and rollback](docs/SYSTEM-UPDATES-AND-ROLLBACK.md)
- [Default applications](docs/DEFAULT-APPLICATIONS.md)
- [Desktop architecture](docs/DESKTOP-ARCHITECTURE.md)
- [Implementation roadmap and release gates](docs/IMPLEMENTATION-ROADMAP.md)

## Quick start

On a Debian 13 or compatible Linux build host:

```sh
sudo apt install debootstrap debian-archive-keyring gpgv wget python3 make
make check
make rootfs
make validate
```

The root filesystem is created at `build/rootfs`. The builder writes only inside this repository's `build/` directory. See [docs/BUILD.md](docs/BUILD.md).

## Repository layout

- `config/`: release identity, kernel policy, and separate Debian/Percent package manifests.
- `scripts/`: rootfs build, first-boot, kernel build, and validation.
- `docs/`: build, release, application, desktop, and architecture notes.
- `system/`: files installed into the target root filesystem.

## License

MIT. See [LICENSE](LICENSE).
