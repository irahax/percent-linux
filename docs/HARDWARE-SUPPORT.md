# Percent Linux hardware support

## Target

Percent's default amd64 installation is intended to behave like a general-purpose Debian desktop foundation: common hardware should be detected and driven without asking users to manually assemble a basic driver stack. The kernel baseline is Debian's generic amd64 configuration with a Percent overlay; firmware is selected from Debian's PC and server hardware coverage.

This is a broad-support target, not a claim that every device ever manufactured is supported. Linux driver availability, firmware redistribution rights and the age/vendor support status of a device still matter.

## Coverage in the Base

| Hardware class | Kernel and firmware foundation | Userspace support |
|---|---|---|
| CPU and platform | x86-64, ACPI, CPU frequency/idle, thermal, Intel/AMD microcode | `lm-sensors`, `acpi`, `upower` |
| Graphics | Intel, AMD/ATI, Nouveau and generic DRM; firmware where Debian can redistribute it | Mesa OpenGL/Vulkan and video acceleration drivers |
| Ethernet | Generic PCI/USB networking from Debian kernel configuration; common Intel, Realtek and server adapters | NetworkManager, ethtool |
| Wi-Fi | cfg80211/mac80211 and vendor families including Intel, Atheros, Realtek, Broadcom, MediaTek and Qualcomm | NetworkManager, wpa_supplicant, rfkill |
| Bluetooth | USB/UART/PCIe transports and Debian firmware | BlueZ |
| Audio | HDA, HDMI, USB audio, Intel SOF/DSP firmware and codec profiles | ALSA, UCM and topology profiles; PipeWire routing in %Shell |
| Keyboard, mouse and touch | USB/Bluetooth HID, PS/2, I2C-HID, multitouch and Wacom foundations | system input stack in %Shell |
| Cameras and capture | V4L2 and USB Video Class | v4l-utils |
| Storage | NVMe, SATA/AHCI, SCSI, USB mass storage, SD/MMC, common filesystems, LUKS, LVM, Btrfs and software RAID | nvme-cli, mmc-utils, smartmontools, mdadm, UDisks2 |
| USB-C and docks | USB host controllers, Type-C, UCSI and Thunderbolt | bolt and fwupd |
| Mobile broadband | USB modem transports, WWAN, QMI and MBIM foundations | ModemManager and usb-modeswitch |
| Sensors and power | ACPI battery/buttons, thermal, I2C and IIO support | UPower, iio-sensor-proxy, lm-sensors |
| Virtual machines | VirtIO block, network and graphics, plus Debian's generic virtual-device drivers | standard system tools |
| Printers and scanners | USB and network peripheral transports | CUPS, IPP, SANE and Avahi discovery |
| Firmware lifecycle | Debian firmware packages for PC and server devices | fwupd where the device and vendor publish compatible metadata |
| Security hardware | TPM and smart-card device foundations | tpm2-tools, pcscd and libccid |

## Firmware policy

The default image includes firmware from Debian's `non-free-firmware` component and related `non-free` packages where required. The set follows Debian's PC and server recommendations, but packages are named explicitly because Percent installs its manifests with APT's `--no-install-recommends` option.

Some devices require firmware that cannot legally be redistributed by Debian, firmware fetched under a vendor license, or a proprietary kernel driver. These are documented exceptions, not evidence that the general driver baseline should be minimal. In particular, the legacy `firmware-ipw2x00` package is excluded from unattended installation because its Debian package requires a separate license acknowledgement; users with affected adapters may install it after reviewing the terms. Percent never auto-accepts license agreements. The installer and release notes must disclose the included non-free firmware and offer a firmware-restricted option where practical.

## Base versus %Shell

Base contains kernel drivers, firmware, device enumeration, hardware-facing system services and non-graphical management tools. %Shell supplies session-facing integration such as PipeWire/WirePlumber routing, desktop portals, Bluetooth and network controls, graphical authentication agents, power UI and device setup screens.

## Validation policy

A successful package build or a clean QEMU boot proves only that the image and kernel can be assembled and booted in that test environment. It does not prove that every physical device works.

Before Percent promotes its custom kernel over Debian's fallback, test at least:
- Intel and AMD laptops with suspend/resume and battery reporting;
- Intel, AMD and supported NVIDIA-open graphics paths;
- multiple Wi-Fi and Bluetooth chipsets;
- HDA, SOF/DSP and USB audio;
- USB UVC cameras, I2C-HID touchpads and touchscreens;
- SD/MMC readers, SATA, NVMe, USB storage and LUKS;
- USB-C/Thunderbolt docks, printers and scanners;
- a QEMU/KVM guest using VirtIO.

Keep the Debian kernel installed as a known-good fallback until the hardware test matrix passes.