# Percent architecture

## Astraea 0.1 boundary

Astraea starts as a Debian 13 root filesystem with Percent release identity. Debian remains the trusted package and system integration foundation for this milestone.

## Base system package layers

The base system has two package manifests:

1. `config/packages.debian-base` contains upstream Debian packages used for the operating-system foundation.
2. `config/packages.percent-base` is reserved for packages built and maintained by Percent.

The rootfs builder installs the Debian manifest first and the Percent manifest second. The Percent manifest may remain empty while Percent components are still being developed; planned projects must not be listed as installable packages before their source, package metadata, dependencies, and tests exist.

This is a package-ownership boundary, not a fork of Debian. Debian continues to provide the initial userspace, init system, package database, libraries, and fallback kernel.

## Kernel policy

Percent's standard/default kernel track is an upstream Linux LTS stable line, selected in `config/kernel.conf`. The selected build target is not a claim that the current rootfs already runs the Percent kernel: the bootstrap builder continues to install Debian's `linux-image-amd64` until Percent's kernel packages pass package inspection, module and initramfs checks, disposable-VM boot validation, and representative hardware tests. The known-good fallback must remain available until upgrade and rollback behavior is verified.

The standard generic amd64 profile must target baseline x86-64 compatibility. It must not require x86-64-v3, AVX2, or other newer CPU features. Hardware-specific tuning and scheduler experiments are separate, measured follow-up work.

## Planned layers

1. **Base system:** Debian bootstrap, release metadata, kernel/initramfs integration, and boot configuration.
2. **Percent repositories:** signed binary repositories for Percent-maintained packages and release metadata.
3. **Aqua:** per-application version selection, source-aware installation, version pinning, and controlled updates.
4. **PUR:** user-maintained build recipes hosted independently from signed binary repositories.
5. **System generations:** explicit system-update transactions, recoverable generations, rollback, and space-aware garbage collection.
6. **Desktop:** %Shell integration with separate compositor adapters.

## Release and application version policy

Percent is not classified as a rolling-release, stable-release, or hybrid-release distribution. Percent release labels use a numeric version and independent channel/type suffixes documented in [RELEASE-AND-VERSIONING.md](RELEASE-AND-VERSIONING.md).

Aqua allows each application to have its own version policy. One application may follow the newest supported upstream version while another remains pinned to an exact user-selected version. Application updates must be visible and user-approved; a pinned version must not be silently replaced. See [AQUA-VERSION-POLICY.md](AQUA-VERSION-POLICY.md).

## System updates and rollback

System updates are separate from Aqua's per-application version selection. The target design stages explicit system transactions, retains bootable generations, and provides rollback without reinstalling the OS. Btrfs is the preferred initial snapshot backend, but snapshots consume space as blocks change. Retention, quotas, deduplication/shared immutable payloads, and dry-run garbage collection are mandatory design requirements.

These are architectural goals, not features currently implemented by the bootstrap milestone. See [SYSTEM-UPDATES-AND-ROLLBACK.md](SYSTEM-UPDATES-AND-ROLLBACK.md).

## Desktop architecture

%Shell is the shared UI, while Hyprland, Niri, MangoWM, and AwesomeWM/Xorg integrations are implemented as separate adapters. Release targets and session-specific limitations are documented in [DESKTOP-ARCHITECTURE.md](DESKTOP-ARCHITECTURE.md).

## Security principles

- Never disable APT signature verification.
- Do not run downloaded package recipes as root without review and isolation.
- Keep build output separate from the host system.
- Verify package provenance, signatures, and checksums.
- Test boot, updates, and rollback in disposable virtual machines before hardware deployment.
