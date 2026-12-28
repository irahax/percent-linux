# Percent architecture

## Rose 0.1 boundary

Rose starts as a Debian 13 root filesystem with Percent release identity. Debian remains the trusted package and system integration foundation for this milestone.

## Kernel policy

Percent's **standard/default kernel track** is upstream Linux **7.3 LTS stable**, initially pinned to 7.3.11. The upstream project lists 7.3 as a longterm release with projected maintenance through October 2028. Linux 7.4 is a separate experimental line and is disabled by default.

The standard generic amd64 profile must target baseline x86-64 compatibility. It must not require x86-64-v3, AVX2, or other newer CPU features. Hardware-specific tuning and scheduler experiments are separate, measured follow-up work.

This selection is recorded in `config/kernel.conf`. It is a selected build target, not a claim that the current rootfs already runs Linux 7.3: the bootstrap builder continues to install Debian Trixie's `linux-image-amd64` until Percent's kernel packages pass package inspection, module and initramfs checks, disposable-VM boot validation, and representative hardware tests. The known-good fallback must remain available until upgrade and rollback behavior is verified.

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
