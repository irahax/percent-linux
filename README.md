# Percent Linux

**Rose 0.1** — *Patience is a virtue.*

Percent is a Debian 13-based Linux distribution project. Rose is the first reproducible bootstrap milestone: a minimal Debian root filesystem customized with Percent identity, package metadata, and build tooling.

## Project status

This repository provides a reproducible Debian-based root-filesystem bootstrap. It is **not yet a bootable ISO** and does not claim a production-ready installer, desktop, package manager, or rollback implementation.

## Base system layers

The base package selection is split into two explicit manifests:

- `config/packages.debian-base`: Debian-supplied foundation packages and the temporary Debian kernel fallback.
- `config/packages.percent-base`: packages built and maintained by Percent. This manifest intentionally contains no installable packages until those packages exist and are tested.

The rootfs builder installs the Debian foundation first, then installs Percent-owned packages when the second manifest contains entries. This keeps upstream components distinct from Percent integration without pretending planned tools are already implemented.

## Design

- Base: Debian 13 (Trixie), built with debootstrap.
- Release model: hybrid stable base with an opt-in newer-package channel.
- Filesystem target: Btrfs by default for future installed systems; ext4 remains available.
- Package ecosystem: Debian packages, Aqua package manager (planned), and PUR recipes (separate repository).
- Desktop: PercentShell (separate project/integration target).

## Quick start

On a Debian 13 or compatible Linux build host:

```sh
sudo apt install debootstrap make
make check
make rootfs
make validate
```

The root filesystem is created at `build/rootfs`. The builder writes only inside this repository's `build/` directory. See [docs/BUILD.md](docs/BUILD.md) and [docs/BASE-SYSTEM.md](docs/BASE-SYSTEM.md).

## Repository layout

- `config/`: release identity, kernel policy, and separate Debian/Percent package manifests.
- `scripts/`: rootfs build and validation.
- `docs/`: build and architecture notes.
- `system/`: files installed into the target root filesystem.

## License

MIT. See [LICENSE](LICENSE).
