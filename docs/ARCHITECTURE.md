# Percent Linux — Architecture

**Version:** 0.1 (Rose)  
**Status:** Approved direction / implementation in progress  
**Codename:** Rose  
**Slogan:** Patience is a virtue.

## Product direction

Percent Linux is a Debian-based desktop distribution. It keeps Debian as its operating-system foundation and maintains its own identity, integration, desktop experience, repositories, and release engineering. Percent is not intended to become a fully independent distribution.

The release model is **hybrid**:

- The operating-system foundation follows a carefully tested Debian stable base.
- Percent-maintained desktop components and selected applications can receive updates on an independent cadence.
- Application updates must not silently destabilize the base operating system.
- Users must be able to select an application's available version independently of the installed system release.

## Core platform

| Area | Initial direction |
|---|---|
| Base distribution | Debian Stable |
| Release model | Hybrid |
| Init and service manager | systemd |
| Desktop session | Wayland-first |
| Window manager | Hyprland |
| Desktop shell | Percent Shell, built with Quickshell / Qt / QML |
| Package foundation | APT / DPKG |
| Percent package manager | Aqua (new implementation; separate project component) |
| Default filesystem | Btrfs |
| Bootloader | GRUB |
| Snapshot mechanism | Btrfs subvolumes and managed snapshots |
| Architecture target | amd64 initially |

## Filesystem and recovery

Btrfs is the default filesystem for supported installations. The installer should offer other filesystems where technically supported, initially including ext4. Filesystem choice must be explicit and must not be presented as a cosmetic toggle.

The default Btrfs layout should use separate subvolumes for the system root and user data. The exact layout, mount options, encryption interaction, and boot integration must be validated before the installer is considered production-ready.

Snapshot and rollback are first-class system features:

- Create a pre-update snapshot before system-level transactions.
- Create a snapshot before high-impact configuration changes.
- Expose available snapshots in a recovery interface.
- Support booting or restoring a known-good system state.
- Keep user data policy explicit; system rollback must not unexpectedly erase personal files.
- Explain that snapshots on the same physical disk are not a substitute for external backups.

The implementation may use established Btrfs tooling rather than inventing a filesystem snapshot engine. Aqua and the system updater should integrate with the snapshot service through a documented interface.

## Application version model

Aqua must treat an application version as an application-level choice, not as a request to downgrade the operating system.

The intended user experience:

- Show available versions for an individual application.
- Include the newest upstream release when it is compatible and distributable.
- Retain older versions when their sources and licensing permit.
- Install or switch versions without replacing unrelated applications.
- Keep incompatible application runtimes and dependencies isolated.
- Make the selected version visible and reversible.

APT remains responsible for the Debian system package graph. Aqua must not bypass dpkg ownership or overwrite files owned by Debian packages. The implementation must distinguish system packages from isolated application packages and define trust, signature verification, provenance, update channels, and cleanup before shipping.

## Hardware and kernel strategy

Percent should prioritize broad hardware compatibility over benchmark-driven kernel customization.

Initial policy:

- Start from Debian's supported kernel packages and firmware ecosystem.
- Detect hardware and select safe, supported defaults.
- Keep laptop power, graphics, Wi-Fi, audio, suspend, and input behavior in the validation matrix.
- Apply only measured, reversible tuning.
- Avoid shipping a single aggressively patched kernel as the universal default.
- Consider optional hardware profiles only after reproducible testing on representative devices.

A custom kernel build is not a prerequisite for the first bootable image.

## Visual and desktop identity

Percent keeps its own visual identity while retaining the agreed Ryoku-inspired design direction: editorial composition, deliberate spacing, strong typography, restrained geometry, and the Percent palette.

The desktop experience is built around Percent Shell and a coherent settings experience. No dock is required as a default; keyboard-first launching and configurable desktop behavior remain priorities.

## Engineering principles

1. Preserve a bootable, recoverable system at every milestone.
2. Prefer mature Debian infrastructure over reimplementing foundational components.
3. Keep the stable base separate from independently updated applications.
4. Never claim hardware support without testing evidence.
5. Make destructive installation and filesystem operations explicit.
6. Keep build outputs reproducible and source-controlled build definitions reviewable.
7. Mark features as planned, experimental, or implemented honestly.

## Initial milestone

The first engineering milestone is a reproducible Debian-based root filesystem with Percent identity, a documented package source policy, a Btrfs installation design, and automated checks. A bootable ISO comes only after the root filesystem, boot flow, installer, and recovery path have been validated.
