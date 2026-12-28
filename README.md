# Percent Linux

**Rose 0.1** — *Patience is a virtue.*

Percent is a Debian 13-based Linux distribution project. Rose is the first reproducible bootstrap milestone: a minimal Debian root filesystem customized with Percent identity, package metadata, and build tooling.

## Project status

This repository provides a reproducible root-filesystem bootstrap. It is **not yet a bootable ISO** and does not claim a production-ready installer, desktop, package manager, or rollback implementation.

## Design

- Base: Debian 13 (Trixie), built with debootstrap.
- Release model: hybrid stable base with an opt-in newer-package channel.
- Filesystem target: Btrfs by default for future installed systems; ext4 remains available.
- Package ecosystem: Debian packages, Aqua package manager (planned), and PUR recipes (separate repository).
- Desktop: PercentShell (separate project/integration target).

## Quick start

On a Debian 13 or compatible Linux build host:

```sh
sudo apt install debootstrap
make rootfs
make validate
```

The root filesystem is created at `build/rootfs`. The builder writes only inside this repository's `build/` directory. See [docs/BUILD.md](docs/BUILD.md).

## Repository layout

- `config/`: release identity and package selections.
- `scripts/`: rootfs build and validation.
- `docs/`: build and architecture notes.
- `system/`: files installed into the target root filesystem.

## License

MIT. See [LICENSE](LICENSE).
