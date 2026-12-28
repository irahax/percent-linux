# Building Rose

## Requirements

Use a Debian 13 (Trixie) or compatible Linux build host. Required tools include `debootstrap`, `sudo`, `chroot`, `mount`, `umount`, and `tar`.

Install the builder dependency on Debian:

```sh
sudo apt install debootstrap
```

## Build

From the repository root, run `sudo ./scripts/build-rootfs.sh`. The output is written to `build/rootfs`.

The builder bootstraps the selected Debian suite, installs the configured base packages, applies Percent identity files, and writes a build manifest.

## Scope

This milestone creates a root filesystem only. It does not create bootloader entries, a kernel image, an initramfs, a partition table, an installer, or a bootable ISO. Those are separate milestones and must be tested in a virtual machine before hardware use. The builder is designed to write only below this repository's `build/` directory; it does not repartition disks or install onto the host.
