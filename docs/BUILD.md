# Building Percent Linux Rose

## Build host requirements

Use a Debian 13 (Trixie) or compatible Linux host with root privileges, network access, and enough free disk space. Install the builder:

```sh
sudo apt install debootstrap make
```

## Build

From the repository root:

```sh
make rootfs
make validate
```

The build bootstraps Debian Trixie, installs the package set in `config/packages.base`, applies Percent release identity, configures the hostname, locale and UTC timezone, prepares a first-boot machine identity, and enables the base networking and time synchronization services.

The current bootstrap package set installs Debian's `linux-image-amd64` with `initramfs-tools`. Percent's selected upstream kernel policy is Linux **7.3 LTS** (minimum stable baseline **7.3.11**), documented in `config/kernel.conf`. Linux 7.4 is reserved for optional experimental testing. The 7.3 selection is not yet the kernel installed by this builder; a dedicated signed package/build pipeline and boot validation are still required before switching the rootfs to it.

APT signature verification remains enabled.

## Clean rebuild

The builder deliberately refuses to overwrite a non-empty rootfs. To rebuild from scratch, remove only the generated project output:

```sh
sudo rm -rf build/rootfs build/manifest.txt
make rootfs
make validate
```

## Current boundary

This creates a configured, kernel-equipped Debian-based root filesystem. It is not yet a bootable installer or ISO: bootloader configuration, partitioning, installer UX, and VM boot testing remain separate tasks. Never test an unverified image by installing it to a physical disk; use a disposable virtual machine first.

All build output stays under `build/`; the scripts do not repartition disks or install onto the build host.
