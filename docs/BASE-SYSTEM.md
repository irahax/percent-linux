# Percent Base System

## Purpose

The Base System is the smallest coherent operating-system foundation from which the rest of Percent Linux is assembled. It includes a practical command-line and administration toolkit, but it is not the desktop environment and it is not the complete distribution installer.

## Ownership boundary

### Debian foundation

`config/packages.debian-base` lists packages supplied by Debian Trixie. Alongside the package manager, GNU/Linux userspace, systemd, NetworkManager, firmware, kernel fallback and boot tools, it provides a broad set of general-purpose utilities:

- GNU foundation: Bash, Coreutils, Diffutils, Findutils, Gawk, Grep, Gzip, sed and tar. These provide the expected shell, file, text, search and archive utilities.
- Shell and terminal workflow: Bash completion, Fish, Zsh, tmux, fzf, Starship, eza, bat, fd, ripgrep, zoxide and Neovim.
- Everyday administration: Git, Lazygit, jq, rsync, file inspection, directory trees, archive tools and a terminal calculator.
- Monitoring and diagnostics: btop, Fastfetch, ncdu, lsof, strace, lshw, dmidecode, lm-sensors, smartmontools and ACPI tools.
- Network troubleshooting: DNS utilities, tracepath, traceroute, ethtool, iw and rfkill.
- Storage support: ext filesystems, Btrfs, exFAT, NTFS, XFS, LVM, LUKS encryption and UDisks2.
- Security and sessions: AppArmor with its kernel LSM enabled, profile-loading service and administration tools; `libpam-systemd` connects login sessions to systemd-logind.
- Hardware services: BlueZ and Broadcom Bluetooth firmware, UPower, Thunderbolt authorization through bolt, firmware lifecycle management through fwupd, mobile broadband through ModemManager, and sensor access through iio-sensor-proxy. Polkit with UDisks2 handles privileged storage operations.
- Audio hardware: ALSA utilities plus UCM/topology profiles and Intel SOF firmware cover HDA, DSP-based laptop audio and USB audio. PipeWire/WirePlumber routing remains in %Shell.
- Graphics: Mesa OpenGL/Vulkan/VA-API/VDPAU userspace drivers complement kernel DRM drivers and vendor firmware; proprietary NVIDIA driver stacks remain separately installable where required.
- Human-interface devices: the generic kernel profile includes USB/Bluetooth HID, I2C-HID, PS/2 touchpads, multitouch panels, Wacom tablets, game-controller foundations and standard input event support.
- Imaging and removable media: V4L2/UVC cameras, SD/MMC readers, USB mass-storage, NVMe/SATA/SCSI and software RAID foundations, with nvme-cli, mmc-utils and mdadm diagnostics.
- Virtual hardware: VirtIO block/network/graphics support is retained for common QEMU/KVM guests.
- Peripherals: CUPS/IPP printing, USB IPP devices, SANE scanner services and Avahi discovery are available in the base.

Bash remains the system's baseline shell. Fish and Zsh are installed as available alternatives; the base setup does not silently change a user's login shell. Debian names the `bat` and `fd` executables `batcat` and `fdfind`; the rootfs build provides compatibility links at `/usr/local/bin/bat` and `/usr/local/bin/fd`. The `which` command is supplied by Debian's essential `debianutils` package, so the manifest records the real provider rather than a nonexistent standalone package.

The base also includes `systemd-zram-generator` for compressed RAM swap and enables the periodic `fstrim.timer` where the storage device supports discard. These provide system-level memory and storage maintenance without binding the image to a desktop.

The Base System deliberately stops before the graphical session: PipeWire, WirePlumber, PulseAudio compatibility, desktop portals, Bluetooth tray/UI tools, polkit authentication agents, file managers, compositor helpers, games, screen recording and development toolchains belong in `%Shell` or optional profiles. GCC, G++, Make, Binutils and the full `build-essential` toolchain are not installed by default; they belong in an optional development profile. `alsa-utils` is a diagnostic layer, not a complete audio server.

The legacy `firmware-ipw2x00` package is intentionally not installed automatically because Debian's package requires a separate license acknowledgement. Owners of those legacy Intel wireless devices can review and install that package explicitly; Percent never pre-accepts firmware license terms.

### Percent-owned layer

`config/packages.percent-base` is reserved for binary packages built and maintained by Percent. It is intentionally empty in this milestone. Do not add a planned component here until it has source code, a Debian package, declared dependencies, and automated package tests.

Percent configuration files and rootfs integration can be developed before every component becomes a separately installable package.

## Build behavior

The rootfs builder:

1. bootstraps Debian Trixie from a pinned `snapshot.debian.org` archive state;
2. installs the Debian foundation and general utility manifest using build-only snapshot APT sources;
3. installs Percent-owned packages if the Percent manifest is non-empty;
4. adds Debian command-name compatibility links, installs the first-boot setup service, and applies Percent release identity and initial system configuration;
5. replaces temporary snapshot sources with the normal live Debian Trixie sources before finalizing the installed rootfs;
6. records package counts, the kernel fallback, snapshot/source/manifest/release hashes, an exact sorted dpkg package lock, and an SPDX 2.3 package-level SBOM;
7. leaves `/etc/machine-id` empty and enables first-boot, network, resolver, time, AppArmor, Bluetooth and periodic TRIM services without starting them inside the build chroot.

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

## First-boot and account policy

The build image contains no shared/default human login account and does not embed a password. On first boot, `percent-firstboot.service` runs from the system console before normal login prompts. It asks for a new username, full name, and password, creates the user with a home directory, grants administrative access through the `sudo` group, locks direct root password login, and writes a completion marker only after the account setup succeeds. A durable pending journal is written before account creation; failures trigger immediate cleanup, and a power loss or forced shutdown is recovered on the next boot by removing the incomplete account and retrying setup. The tty1 login prompt is gated on the completion marker. The machine ID is intentionally empty in the image; the first-boot setup creates a unique machine ID before completing account setup.

## Firmware policy

The default amd64 image enables Debian `main`, `contrib`, `non-free`, and `non-free-firmware`. Its firmware selection follows Debian's PC and server firmware coverage rather than a short vendor allow-list: Intel/AMD microcode; Intel, AMD, NVIDIA-open, ASPEED and Cirrus graphics/device firmware; SOF and Intel audio firmware; and firmware for Intel, Realtek, Qualcomm/Atheros, Broadcom, MediaTek, Marvell, legacy Wi-Fi, Ethernet and server adapters. The package list is explicit because the rootfs builder uses `--no-install-recommends`; this prevents an incomplete firmware meta-package install. `cryptsetup-initramfs` supplies the initramfs hooks needed for LUKS-encrypted root/data layouts.

Firmware still has legal and technical limits: Debian cannot redistribute every vendor blob, and some devices require separately supplied firmware or proprietary drivers. Users can inspect the installed firmware package set. The installer must disclose the inclusion of non-free firmware and, where practical, offer a firmware-restricted installation choice.

## Build traceability and reproducibility

The build uses a dated immutable Debian snapshot for both debootstrap and APT package resolution; the installed system receives live Debian mirrors only after package installation completes. The package lock records exact installed package versions and architectures. The SPDX 2.3 SBOM is generated from that lock and checked against it during validation. The build manifest records the snapshot ID, source/manifest/release hashes, package-lock checksum, SBOM checksum, and a snapshot-derived `SOURCE_DATE_EPOCH`. CI normalizes archive ordering, ownership, timestamps, and gzip headers and publishes a separate SHA-256 checksum. This fixes package-input drift and makes the package inventory traceable; full bit-for-bit rebuild equivalence still requires comparing independently generated rootfs artifacts.

## Current limitations

- The Debian kernel remains the bootstrap fallback; Percent kernel integration is not yet validated.
- GRUB tooling and platform modules are included, but disk installation, final boot configuration, BIOS/UEFI boot tests, and a bootable ISO belong to the separate boot-system milestone.
- Aqua, Percent Init, Percent Update, and Percent Hardware Tools are planned components, not installable packages yet.
- An empty Percent package manifest is expected and valid.
- Package selection and static validation do not replace a clean rootfs build, package-resolution check, and boot tests on supported hardware.
- The Base targets broad upstream-supported amd64 hardware, not a guarantee for every device ever released. Physical-device validation is still required across representative Intel/AMD laptops, desktops, Wi-Fi chipsets, GPUs, cameras, audio DSPs, docks, printers, scanners and storage controllers.
- A small number of vendor-specific devices may still need firmware that Debian cannot redistribute, proprietary vendor drivers or optional device-specific packages.
- PipeWire/WirePlumber routing, Bluetooth audio UI, portals, graphical polkit agents and desktop power/network controls remain part of `%Shell`, while the kernel drivers, firmware and non-graphical hardware services are in Base.
