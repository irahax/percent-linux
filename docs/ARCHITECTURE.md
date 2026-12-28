# Percent architecture

## Rose 0.1 boundary

Rose starts as a Debian 13 root filesystem with Percent release identity. Debian remains the trusted package and system integration foundation for this milestone.

## Kernel policy

Percent selects the upstream **Linux 7.3 LTS** line as its target kernel, with a minimum initial stable baseline of **7.3.11** (current at the time this policy was recorded). The upstream project lists 7.3 as a longterm release with projected maintenance through October 2028. Linux 7.4 is reserved as an optional experimental line and is not the default.

This selection is recorded in `config/kernel.conf`. It is a target policy, not a claim that the current rootfs already runs Linux 7.3: the present bootstrap builder still installs Debian Trixie's `linux-image-amd64`. Replacing it requires a separately packaged, signed, reproducible kernel build plus initramfs, module, firmware, upgrade, and VM boot validation.

## Planned layers

1. **Base system:** Debian bootstrap, release metadata, kernel/initramfs integration, and boot configuration.
2. **Percent repositories:** signed binary repositories for Percent-maintained packages and release metadata.
3. **Aqua:** a source-aware package front end. Debian remains the initial backend; PUR recipe support is a separate implementation phase.
4. **PUR:** user-maintained build recipes hosted independently from signed binary repositories.
5. **Storage:** Btrfs as the preferred installation target, with snapshot and rollback tooling designed and tested before being advertised.
6. **Desktop:** PercentShell integration, kept independently buildable from the base system.

## Release model

The intended hybrid model keeps the base on Debian stable while allowing explicitly selected newer packages through a separate channel. Channel pinning, signing, reproducible package builds, and upgrade tests are prerequisites before enabling that channel for users.

## Security principles

- Never disable APT signature verification.
- Do not run downloaded package recipes as root without review and isolation.
- Keep build output separate from the host system.
- Test boot, upgrades, and rollback in virtual machines before hardware deployment.
