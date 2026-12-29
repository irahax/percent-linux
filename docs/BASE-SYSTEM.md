# Percent Base System

## Purpose

The Base System is the smallest coherent operating-system foundation from which the rest of Percent Linux is assembled. It includes a practical command-line and administration toolkit, but it is not the desktop environment and it is not the complete distribution installer.

## Ownership boundary

### Debian foundation

`config/packages.debian-base` lists packages supplied by Debian Trixie. Alongside the package manager, GNU/Linux userspace, systemd, NetworkManager, firmware, kernel fallback and boot tools, it provides a broad set of general-purpose utilities:

- Shell and terminal workflow: Bash completion, Fish, Zsh, tmux, fzf, Starship, eza, bat, fd, ripgrep, zoxide and Neovim. Fish receives the system-wide Percent Starship Pill preset; Bash remains the default login shell.
- Everyday administration: Git, Lazygit, jq, rsync, file inspection, directory trees, archive tools and a terminal calculator.
- Monitoring and diagnostics: btop, Fastfetch, ncdu, lsof, strace, lshw, dmidecode, lm-sensors, smartmontools and ACPI tools.
- Network troubleshooting: DNS utilities, tracepath, traceroute, ethtool, iw and rfkill.
- Storage support: ext filesystems, Btrfs, exFAT, NTFS, XFS, LVM and LUKS encryption tools.

Bash remains the system's baseline shell. Fish and Zsh are installed as available alternatives; the base setup does not silently change a user's login shell. Debian names the `bat` and `fd` executables `batcat` and `fdfind`; the rootfs build provides compatibility links at `/usr/local/bin/bat` and `/usr/local/bin/fd`. The `which` command is supplied by Debian's essential `debianutils` package, so the manifest records the real provider rather than a nonexistent standalone package.

Desktop-only stacks, compositor-specific helpers, games, screen recording, virtual-machine suites, development toolchains and branded Ryoku utilities are deliberately not part of this general base set. They belong in separate desktop or optional profiles when Percent has a tested profile mechanism.

### Percent-owned layer

`config/packages.percent-base` is reserved for binary packages built and maintained by Percent. It is intentionally empty in this milestone. Do not add a planned component here until it has source code, a Debian package, declared dependencies, and automated package tests.

Percent configuration files and rootfs integration can be developed before every component becomes a separately installable package.

## Build behavior

The rootfs builder:

1. bootstraps Debian Trixie from a pinned `snapshot.debian.org` archive state;
2. installs the Debian foundation and general utility manifest using build-only snapshot APT sources;
3. installs Percent-owned packages if the Percent manifest is non-empty;
4. adds Debian command-name compatibility links, installs the first-boot setup service, and applies Percent release identity and initial system configuration;
5. replaces temporary snapshot sources with the normal live Debian Trixie sources before finalizing the installed rootfs;
6. records package counts, the kernel fallback, snapshot/source/manifest/release hashes, an exact sorted dpkg package lock, and an SPDX 2.3 package-level SBOM;
7. leaves `/etc/machine-id` empty and enables first-boot, network, resolver, and time services without starting them inside the build chroot.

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

## Fish and terminal prompt

The base image installs a system-wide Starship Pill preset at `/etc/percent/starship.toml` and a Fish initializer at `/etc/fish/conf.d/percent-starship.fish`. The prompt follows the Ryoku Pill layout and behavior, with Percent palette roles and the `Ꙥ` prompt character. It includes the directory, Git branch, command duration, and success/error character states.

Fish initializes Starship only for interactive sessions. Users can override `STARSHIP_CONFIG` in their own Fish configuration. This integration does not change the default login shell or replace user-owned Fish configuration.

## First-boot and account policy

The build image contains no shared/default human login account and does not embed a password. On first boot, `percent-firstboot.service` runs from the system console before normal login prompts. It asks for a new username, full name, and password, creates the user with a home directory, grants administrative access through the `sudo` group, locks direct root password login, and writes a completion marker only after the account setup succeeds. If setup fails after creating the account, the script removes the partial account so the next boot can retry. The machine ID is intentionally empty in the image; the first-boot setup creates a unique machine ID before completing account setup.

## Firmware policy

The default amd64 image enables Debian `main`, `contrib`, `non-free`, and `non-free-firmware` and includes the selected Debian firmware packages, including Intel microcode. This favors broad hardware support. Firmware remains Debian-provided and subject to each package's upstream redistribution terms; users must be able to review installed firmware packages and the release documentation must disclose the proprietary-firmware inclusion. A future installer should offer a firmware-restricted choice where practical.

## Build traceability and reproducibility

The build uses a dated immutable Debian snapshot for both debootstrap and APT package resolution; the installed system receives live Debian mirrors only after package installation completes. The package lock records exact installed package versions and architectures. The SPDX 2.3 SBOM is generated from that lock and checked against it during validation. The build manifest records the snapshot ID, source/manifest/release hashes, package-lock checksum, SBOM checksum, and a snapshot-derived `SOURCE_DATE_EPOCH`. CI normalizes archive ordering, ownership, timestamps, and gzip headers and publishes a separate SHA-256 checksum. This fixes package-input drift and makes the package inventory traceable; full bit-for-bit rebuild equivalence still requires comparing independently generated rootfs artifacts.

## Current limitations

- The Debian kernel remains the bootstrap fallback; Percent kernel integration is not yet validated.
- GRUB tooling and platform modules are included, but disk installation, final boot configuration, BIOS/UEFI boot tests, and a bootable ISO belong to the separate boot-system milestone.
- Aqua, Percent Init, Percent Update, and Percent Hardware Tools are planned components, not installable packages yet.
- An empty Percent package manifest is expected and valid.
- Package selection and static validation do not replace a clean rootfs build, package-resolution check, and boot tests on supported hardware.
