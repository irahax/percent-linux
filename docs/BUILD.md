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

The base package set includes the Debian kernel metapackage, initramfs-tools, systemd, NetworkManager, storage utilities, hardware discovery tools, and available firmware packages. APT signature verification remains enabled.

## Clean rebuild

The builder deliberately refuses to overwrite a non-empty rootfs. To rebuild from scratch, remove only the generated project output:

```sh
sudo rm -rf build/rootfs build/manifest.txt
make rootfs
make validate
```

## Current boundary

This creates a configured, kernel-equipped root filesystem. It is not yet a bootable installer or ISO: bootloader configuration, partitioning, installer UX, and VM boot testing remain separate tasks. Never test an unverified image by installing it to a physical disk; use a disposable virtual machine first.

All build output stays under `build/`; the scripts do not repartition disks or install onto the build host.
