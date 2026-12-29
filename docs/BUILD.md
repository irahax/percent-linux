# Building Percent Linux Astraea

## Root filesystem

Use a Debian 13 (Trixie) or compatible Linux host with root privileges, network access, and enough free disk space.

```sh
sudo apt install debootstrap debian-archive-keyring gpgv wget python3 make
make rootfs
make validate
make check
```

This creates a configured Debian-based root filesystem. NetworkManager is explicitly integrated with systemd-resolved. The builder diverts Debian's `/etc/os-release` path with `dpkg-divert` before installing Percent identity, so later `base-files` upgrades do not replace the Percent-owned file. It also gates the tty1 getty on first-boot completion and retains the target if mount cleanup cannot be confirmed. CI validates manifest packages, dpkg consistency, service enablement, the first-boot retry/recovery flow, os-release diversion, locale and DNS configuration, archive-keyring trust, GRUB BIOS/UEFI module files, runtime binaries, and kernel/initramfs contents. The build records the package lock and SPDX SBOM in `build/`. Positive and negative validator fixtures run before the real build. This is a root filesystem artifact, not a bootable installer or ISO.

`make validate` can run without root; in that case it reports the protected `/etc/shadow` check as skipped. Use `sudo make validate` to verify root-account locking as well.

## Percent kernel packages

The selected upstream target is Linux **7.3.11** from the 7.3 LTS stable line.

On a Debian/Ubuntu amd64 build host, install the kernel build dependencies:

```sh
sudo apt-get update
sudo apt-get install -y bc bison build-essential debhelper flex git libdw-dev libelf-dev libncurses-dev libssl-dev openssl pahole dwarves fakeroot qemu-system-x86 rsync wget xz-utils zstd
make kernel
```

The build fetches the pinned upstream stable tag, extracts Debian's checksum-pinned generic amd64 config from the dated Debian snapshot, applies `config/kernel-percent.config`, and validates the generated `.config` after `olddefconfig`. It verifies the exact `kernelrelease` before creating Debian packages under `build/kernel-packages/`. Run `make test-kernel-config` for the fast config regression suite. After a successful build, run `scripts/validate-kernel-packages.sh` and the QEMU smoke test `sudo scripts/test-kernel-boot.sh`. GitHub Actions performs these checks on relevant pull requests and uploads the resulting packages as an artifact.

The kernel remains a CI artifact, not the installed default. QEMU verifies only that the image reaches a minimal initramfs; separate BIOS/UEFI virtual-machine and physical-hardware tests are still required. The RootFS continues using Debian's known-good kernel until those release gates pass.

## Safety boundary

Do not install an unverified kernel on the host machine. Keep the existing working kernel available and test new builds in a disposable virtual machine first.

## GRUB bootloader support

The base rootfs includes GRUB 2 common tooling and both amd64 platform module sets:
BIOS/PC (`grub-pc-bin`) and UEFI (`grub-efi-amd64-bin`). The default configuration
is seeded at `/etc/default/grub`; the validator checks the Percent distributor
label and keeps automatic probing of other operating systems disabled by default.

The rootfs build deliberately does **not** install GRUB to a disk, write an MBR,
create an EFI boot entry, or generate a final device-specific boot configuration.
Those operations require the actual target disk and boot mode and belong to the
later disk-layout/boot integration stage. Do not install `grub-pc` or
`grub-efi-amd64` in the generic rootfs build: their maintainer scripts can
request a boot-device choice and should only be used by a platform-aware
installation flow.

CI checks that the GRUB tools and both amd64 module directories exist. A real
BIOS/UEFI boot test is still required before calling the image bootable.
