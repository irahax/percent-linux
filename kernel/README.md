# Percent Kernel

Percent's standard kernel profile targets the upstream Linux **7.3 LTS stable** line, pinned by release tag **7.3.11** and immutable source commit `5e357b17c0c27529e0b1b9f1cf9abac3050b4d6f` for this development build. Linux 7.4 remains a separate experimental track and is not selected by default.

## Design goals

- Generic amd64 kernel; preserve the baseline x86-64 CPU target.
- Keep Debian's kernel available as a fallback until the Percent kernel has passed package, boot, VM, and hardware validation.
- Avoid CPU-specific compiler flags, x86-64-v2/v3 requirements, scheduler experiments, arbitrary timer changes, and disabling security features.
- Keep broad laptop and desktop support instead of optimizing for one machine.

## Percent configuration profile

The build starts from the upstream source tree's own `x86_64_defconfig`, then merges `config/kernel-percent.config` and runs `olddefconfig`. This keeps the baseline aligned with the exact kernel release being built; a Debian 6.12 configuration must not be reused against a different upstream kernel version. `CONFIG_LOCALVERSION="-percent"` is the only source of the local suffix; `LOCALVERSION_AUTO` is disabled. The builder checks `make kernelrelease` and fails unless it is exactly `7.3.11-percent`. Debian package metadata uses the independent package version `7.3.11-percent1`.

The profile explicitly keeps Btrfs and Ext4 built into the kernel so either can serve as a root filesystem without depending on an early module load. XFS and VFAT remain modules. Common SATA/AHCI, SCSI disk, NVMe, and USB host/storage support are requested as modules. The wireless stack includes cfg80211/mac80211 plus common Intel, Broadcom, Qualcomm/Atheros, Realtek, and MediaTek PCI/USB/SDIO adapters. Graphics modules include Intel i915, AMDGPU, legacy AMD/ATI Radeon, and Nouveau. Wired Ethernet covers Intel e1000e/igc and Realtek r8169. Device Mapper and dm-crypt are built as modules for LUKS support; the Base System includes `cryptsetup-initramfs` so an installer can place the required modules and hooks in an encrypted-root initramfs. ACPI, CPU frequency scaling, CPU idle, thermal management, firmware loading, EFI stub, initramfs, and devtmpfs are required. The x86-64 profile explicitly selects the supported `CONFIG_PAGE_SIZE_4KB=y` choice. Kconfig derives the `CONFIG_PAGE_SIZE_LESS_THAN_256KB` guard required by Btrfs from that selection; the validator checks both settings, and the QEMU initramfs test confirms the running kernel reports 4 KiB pages.

PSI and memory cgroups provide resource-pressure visibility and resource accounting. ZRAM/ZSMALLOC are modules only: the kernel makes the capability available, but this build does not enable a ZRAM swap policy automatically. The userspace memory policy must be decided and tested separately.

The profile does not claim a measurable speed increase. These options improve observability and provide a coherent feature baseline; performance changes must be demonstrated by repeatable benchmarks on representative hardware.

## Build

Run:

```sh
make kernel
```

Set `PERCENT_KERNEL_JOBS` to a positive integer to control build parallelism. The default is two jobs to avoid excessive memory pressure on small builders.

The builder:
1. Fetches the selected upstream stable tag and checks that the checked-out commit matches the tag.
2. Generates the matching upstream `x86_64_defconfig`, merges the Percent hardware and policy fragment, and runs `olddefconfig`.
3. Rejects a configuration if required boot, filesystem, page-size guard, power, storage, Wi-Fi, graphics, encryption, or module options were dropped.
4. Builds Debian kernel packages with a stable local version suffix.
5. Extracts and checks the image package, modules, and embedded kernel configuration.
6. Writes package checksums and build provenance, including the upstream commit and configuration-fragment hash.

## Automated validation

The GitHub Actions workflow runs the configuration unit tests, builds the Debian packages, validates package contents, and boots the resulting kernel in QEMU with a minimal initramfs. It also checks the guest's reported base page size. The QEMU check confirms that the kernel can initialize and reach userspace; it is not a substitute for testing real storage, Wi-Fi, graphics, suspend/resume, or installation on physical devices.

Useful local checks:

```sh
bash scripts/test-kernel-config.sh
bash scripts/validate-kernel-packages.sh build/kernel-packages 7.3.11-percent1
sudo bash scripts/test-kernel-boot.sh build/kernel-packages 7.3.11-percent1
```

## Release gates

The kernel is **not yet approved as the installed default**. Before integration into the RootFS or a signed APT repository, require all of the following:

- Successful clean build and package-content validation, including exact `7.3.11-percent` release naming and presence of representative Wi-Fi, GPU, and dm-crypt modules.
- Successful QEMU initramfs boot.
- Disposable VM tests for BIOS and UEFI boot, root-on-Btrfs and root-on-Ext4, networking, package installation/removal, and initramfs regeneration.
- Hardware testing on older Intel laptops, AMD/ATI graphics, common Wi-Fi adapters, SATA and NVMe storage, USB, audio, suspend/resume, thermal management, and CPU frequency scaling.
- A tested rollback path to the Debian kernel.
- Repeatable performance and memory measurements against the Debian fallback on the same hardware.

Until those gates are met, keep `linux-image-amd64` in the RootFS as the known-good fallback. The Percent kernel packages remain CI artifacts and must not be published as the default signed repository kernel yet.
