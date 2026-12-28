# Percent Base System

## Purpose

The Base System is the smallest coherent operating-system foundation from which the rest of Percent Linux is assembled. It includes a practical command-line and administration toolkit, but it is not the desktop environment and it is not the complete distribution installer.

## Ownership boundary

### Debian foundation

`config/packages.debian-base` lists packages supplied by Debian Trixie. Alongside the package manager, GNU/Linux userspace, systemd, NetworkManager, firmware, kernel fallback and boot tools, it provides a broad set of general-purpose utilities:

- Shell and terminal workflow: Bash completion, Fish, Zsh, tmux, fzf, Starship, eza, bat, fd, ripgrep, zoxide and Neovim.
- Everyday administration: Git, Lazygit, jq, rsync, file inspection, directory trees, archive tools and a terminal calculator.
- Monitoring and diagnostics: btop, Fastfetch, ncdu, lsof, strace, lshw, dmidecode, lm-sensors, smartmontools and ACPI tools.
- Network troubleshooting: DNS utilities, tracepath, traceroute, ethtool, iw and rfkill.
- Storage support: ext filesystems, Btrfs, exFAT, NTFS, XFS, LVM and LUKS encryption tools.

Bash remains the system's baseline shell. Fish and Zsh are installed as available alternatives; the base setup does not silently change a user's login shell. Debian names the `bat` and `fd` executables `batcat` and `fdfind`; the rootfs build provides compatibility links at `/usr/local/bin/bat` and `/usr/local/bin/fd`.

Desktop-only stacks, compositor-specific helpers, games, screen recording, virtual-machine suites, development toolchains and branded Ryoku utilities are deliberately not part of this general base set. They belong in separate desktop or optional profiles when Percent has a tested profile mechanism.

### Percent-owned layer

`config/packages.percent-base` is reserved for binary packages built and maintained by Percent. It is intentionally empty in this milestone. Do not add a planned component here until it has source code, a Debian package, declared dependencies, and automated package tests.

Percent configuration files and rootfs integration can be developed before every component becomes a separately installable package.

## Build behavior

The rootfs builder:

1. bootstraps Debian Trixie with debootstrap;
2. installs the Debian foundation and general utility manifest;
3. installs Percent-owned packages if the Percent manifest is non-empty;
4. adds Debian command-name compatibility links and applies Percent release identity and initial system configuration;
5. records package counts, the kernel fallback, the configured Debian mirror, source/manifest/release-file hashes, and a sorted inventory of every installed package with its exact version, architecture, and dpkg state;
6. leaves `/etc/machine-id` empty for first boot and enables the network and time services without starting them inside the build chroot.

Run:

```sh
make check-base-manifests
make check
```

A complete rootfs build additionally requires a compatible Debian build host, root privileges, network access, and debootstrap:

```sh
make rootfs
make validate
```

## First-boot and account policy

The build image contains no shared/default human login account and does not embed a password. The installer/first-boot workflow must create the first administrator account interactively, grant administrative access through the `sudo` group, and keep direct root login disabled for normal use. Until that workflow exists, the rootfs is a build artifact and must not be presented as ready for end-user login. The machine ID is intentionally empty in the image so each installed machine generates its own identity.

## Firmware policy

The default amd64 image enables Debian `main`, `contrib`, `non-free`, and `non-free-firmware` and includes the selected Debian firmware packages, including Intel microcode. This favors broad hardware support. Firmware remains Debian-provided and subject to each package's upstream redistribution terms; users must be able to review installed firmware packages and the release documentation must disclose the proprietary-firmware inclusion. A future installer should offer a firmware-restricted choice where practical.

## Build traceability and reproducibility

The package lock records exact installed package versions and architectures. The build manifest records hashes for the package manifests, APT source definition, and Percent release metadata. CI normalizes archive ordering, ownership, timestamps, and gzip headers. This makes the packaged artifact deterministic for identical build inputs; it does not yet make package resolution reproducible because the Debian repositories are rolling. A future release process must pin a dated Debian snapshot or an equivalent immutable repository state before claiming bit-for-bit reproducible rootfs builds.

## Current limitations

- The Debian kernel remains the bootstrap fallback; Percent kernel integration is not yet validated.
- GRUB tooling and platform modules are included, but disk installation, final boot configuration, BIOS/UEFI boot tests, and a bootable ISO belong to the separate boot-system milestone.
- Aqua, Percent Init, Percent Update, and Percent Hardware Tools are planned components, not installable packages yet.
- An empty Percent package manifest is expected and valid.
- Package selection and static validation do not replace a clean rootfs build, package-resolution check, and boot tests on supported hardware.
