# Building Rose

## Requirements

Use a Debian 13 (Trixie) or compatible Linux build host. Install the builder dependency:

```sh
sudo apt install debootstrap make
```

## Build

From the repository root:

```sh
make rootfs
make validate
```

The builder bootstraps the selected Debian suite, installs the configured base packages, applies Percent identity files, and writes a build manifest.

## Scope

This milestone creates a root filesystem only. It does not create bootloader entries, a kernel image, an initramfs, a partition table, an installer, or a bootable ISO. Those are separate milestones and must be tested in a virtual machine before hardware use. The builder writes only below this repository's `build/` directory; it does not repartition disks or install onto the host.

To invoke the scripts manually, use `sudo bash scripts/build-rootfs.sh` and `bash scripts/validate-rootfs.sh`.
