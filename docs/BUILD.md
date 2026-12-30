# Building Percent Linux Astraea

## Root filesystem

Use a Debian 13 (Trixie) or compatible Linux host with root privileges, network access, and enough free disk space.

```sh
sudo apt install debootstrap debian-archive-keyring gpgv wget python3 make
make rootfs
make validate
make check
```

This creates a configured Debian-based root filesystem. NetworkManager is explicitly integrated with systemd-resolved. CA certificates are seeded during debootstrap so the first HTTPS APT update has a trust store, and the builder replaces bootstrap APT entries with one reviewed deb822 source file. CI validates every manifest package, dpkg consistency, systemd service enablement, locale and DNS configuration, archive-keyring trust, GRUB BIOS/UEFI module files, runtime binaries, and kernel/initramfs contents. The build also records every installed package and version in `build/packages.lock.tsv`, with its checksum and package count in `build/manifest.txt`. Positive and negative validator fixtures run before the real build. This is a root filesystem artifact, not a bootable installer or ISO.

## Percent kernel packages

The selected upstream target is Linux **7.3.11** from the 7.3 LTS stable line.

On a Debian/Ubuntu amd64 build host, install the kernel build dependencies:

```sh
sudo apt-get update
sudo apt-get install -y bc bison build-essential debhelper flex git libdw-dev libelf-dev libncurses-dev libssl-dev openssl pahole dwarves fakeroot rsync xz-utils zstd
make kernel
```

The build fetches the pinned upstream stable tag and the checksum-pinned Debian `linux-config-6.12` package. It extracts Debian's `config.amd64_none_amd64` generic amd64 baseline, merges Percent's hardware overlay, runs `olddefconfig`, and verifies that the kernel release is exactly `7.3.11-percent` before packaging. This avoids starting from the deliberately small upstream `x86_64_defconfig` and preserves Debian's broad distribution-level driver selection. The Debian package version is `7.3.11-percent1`; the kernel's own release string has only one `-percent` suffix. The package profile includes common Intel, AMD/ATI, NVIDIA open-source graphics, Intel/Atheros/Realtek/MediaTek Wi-Fi, wired Ethernet, Btrfs/Ext4, and dm-crypt modules. GitHub Actions performs the same build through `.github/workflows/kernel.yml` and uploads the packages as an artifact.

The initramfs mounts devtmpfs itself, so the kernel's optional automount-at-rootfs switch is not a boot requirement. The build profile is a broad generic amd64 baseline rather than a hand-picked minimal kernel. It retains Debian's device-driver coverage and explicitly checks laptop input/touch devices, USB cameras, SD/MMC card readers, Thunderbolt, USB Type-C, WWAN, VirtIO, Wi-Fi, graphics, audio, storage, filesystems, ACPI and AppArmor. It is not a substitute for testing the resulting kernel on physical machines. Review the generated packages and test installation, initramfs generation, and boot in a disposable virtual machine before integrating them into the rootfs. The rootfs builder intentionally continues using Debian's kernel until those checks pass.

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
