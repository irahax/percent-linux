# Percent Base System

## Purpose

The Base System is the smallest coherent operating-system foundation from which the rest of Percent Linux is assembled. It is not the desktop environment and it is not the complete distribution installer.

## Ownership boundary

### Debian foundation

`config/packages.debian-base` lists packages supplied by Debian Trixie. It currently provides the initial package manager, GNU/Linux userspace, systemd and device management, networking tools, hardware discovery, firmware packages, storage tools, initramfs tooling, and a Debian kernel fallback.

### Percent-owned layer

`config/packages.percent-base` is reserved for binary packages built and maintained by Percent. It is intentionally empty in this milestone. Do not add a planned component here until it has source code, a Debian package, declared dependencies, and automated package tests.

Percent configuration files and rootfs integration can be developed before every component becomes a separately installable package.

## Build behavior

The rootfs builder:

1. bootstraps Debian Trixie with debootstrap;
2. installs the Debian foundation manifest;
3. installs Percent-owned packages if the Percent manifest is non-empty;
4. applies Percent release identity and initial system configuration;
5. records both package counts and the kernel fallback in the build manifest.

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

## Current limitations

- The Debian kernel remains the bootstrap fallback; Percent kernel integration is not yet validated.
- GRUB integration and a bootable ISO are not implemented by this base milestone.
- Aqua, Percent Init, Percent Update, and Percent Hardware Tools are planned components, not installable packages yet.
- An empty Percent package manifest is expected and valid.
