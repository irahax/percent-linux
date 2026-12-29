#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_FILE="${1:-}"
if [[ -z "$CONFIG_FILE" || ! -s "$CONFIG_FILE" ]]; then
  echo "Usage: $0 PATH_TO_KERNEL_DOT_CONFIG" >&2
  exit 2
fi

required=(
  CONFIG_64BIT=y CONFIG_X86_64=y CONFIG_MODULES=y
  CONFIG_BLK_DEV_INITRD=y CONFIG_DEVTMPFS=y
  CONFIG_FW_LOADER=y CONFIG_EXT4_FS=y CONFIG_EFI_STUB=y
  CONFIG_PSI=y CONFIG_CGROUPS=y CONFIG_MEMCG=y
  CONFIG_ACPI=y CONFIG_ACPI_AC=y CONFIG_ACPI_BATTERY=y CONFIG_ACPI_BUTTON=y
  CONFIG_CPU_FREQ=y CONFIG_CPU_IDLE=y CONFIG_THERMAL=y
  CONFIG_SECURITY=y CONFIG_SECURITY_APPARMOR=y CONFIG_DEFAULT_SECURITY_APPARMOR=y
  CONFIG_SECURITY_DMESG_RESTRICT=y
  CONFIG_BT=y CONFIG_BT_BREDR=y CONFIG_BT_LE=y CONFIG_BT_HCIBTUSB=y
  CONFIG_SOUND=y CONFIG_SND=m
  CONFIG_ATA=y CONFIG_SCSI=y CONFIG_USB=y
  CONFIG_SERIAL_8250=y CONFIG_SERIAL_8250_CONSOLE=y
  CONFIG_ZRAM=m CONFIG_ZSMALLOC=m
  'CONFIG_LOCALVERSION="-percent"'
  CONFIG_RFKILL=y CONFIG_WLAN=y CONFIG_CFG80211=m CONFIG_MAC80211=m
  CONFIG_BLK_DEV_DM=m CONFIG_DM_CRYPT=m
  CONFIG_I2C=y CONFIG_HID=y CONFIG_INPUT=y
  CONFIG_MEDIA_SUPPORT=y CONFIG_MEDIA_CAMERA_SUPPORT=y CONFIG_MEDIA_USB_SUPPORT=y
)
for option in "${required[@]}"; do
  grep -Fqx "$option" "$CONFIG_FILE" || {
    echo "Required Percent kernel option missing or wrong: $option" >&2
    exit 1
  }
done

grep -Eq '^CONFIG_BTRFS_FS=(y|m)

grep -qx '# CONFIG_LOCALVERSION_AUTO is not set' "$CONFIG_FILE" || {
  echo "Automatic SCM local-version suffixes must be disabled." >&2
  exit 1
}

# x86-64 fixes the base page size in architecture headers rather than
# exposing CONFIG_PAGE_SIZE_4KB as a selectable Kconfig option.
grep -qx 'CONFIG_PAGE_SIZE_LESS_THAN_256KB=y' "$CONFIG_FILE" || {
  echo "Btrfs page-size guard is not enabled in the generated kernel config." >&2
  exit 1
}

modules=(
  CONFIG_SATA_AHCI=m CONFIG_BLK_DEV_SD=m CONFIG_NVME_CORE=m
  CONFIG_BLK_DEV_NVME=m CONFIG_USB_XHCI_HCD=m CONFIG_USB_STORAGE=m
  CONFIG_DRM=m CONFIG_DRM_I915=m CONFIG_DRM_RADEON=m
  CONFIG_DRM_AMDGPU=m CONFIG_DRM_NOUVEAU=m
  CONFIG_IWLWIFI=m CONFIG_IWLMVM=m
  CONFIG_ATH9K=m CONFIG_ATH9K_PCI=m CONFIG_ATH9K_HTC=m
  CONFIG_ATH10K=m CONFIG_ATH10K_PCI=m CONFIG_ATH10K_USB=m
  CONFIG_ATH11K=m CONFIG_ATH11K_PCI=m
  CONFIG_RTW88_8822BE=m CONFIG_RTW88_8822CE=m CONFIG_RTW88_8821CE=m
  CONFIG_RTW88_8822BU=m
  CONFIG_RTW89_8851BE=m CONFIG_RTW89_8852BE=m CONFIG_RTW89_8852CE=m
  CONFIG_MT7921E=m CONFIG_MT7921U=m CONFIG_MT7925E=m CONFIG_MT7925U=m
  CONFIG_BT_HCIUART=m CONFIG_BT_INTEL_PCIE=m CONFIG_BT_ATH3K=m
  CONFIG_SND_HDA_INTEL=m CONFIG_SND_HDA_ACPI=m CONFIG_SND_HDA_GENERIC=m
  CONFIG_SND_HDA_CODEC_REALTEK=m CONFIG_SND_HDA_CODEC_HDMI=m CONFIG_SND_USB_AUDIO=m
  CONFIG_E1000E=m CONFIG_IGC=m CONFIG_R8169=m
)
for option in "${modules[@]}"; do
  grep -qx "$option" "$CONFIG_FILE" || {
    echo "Required hardware module missing or wrong: $option" >&2
    exit 1
  }
done

# These drivers may be built-in or modules depending on upstream dependencies.
hardware_support=(
  CONFIG_I2C_CHARDEV CONFIG_I2C_I801 CONFIG_I2C_PIIX4
  CONFIG_HID_GENERIC CONFIG_HID_MULTITOUCH CONFIG_HID_WACOM
  CONFIG_INPUT_EVDEV CONFIG_I2C_HID CONFIG_I2C_HID_ACPI CONFIG_MOUSE_PS2
  CONFIG_MMC CONFIG_MMC_BLOCK CONFIG_MMC_SDHCI CONFIG_MMC_SDHCI_PCI CONFIG_MMC_SDHCI_ACPI
  CONFIG_VIDEO_DEV CONFIG_USB_VIDEO_CLASS
  CONFIG_THUNDERBOLT CONFIG_TYPEC CONFIG_TYPEC_UCSI
  CONFIG_WWAN CONFIG_USB_WDM CONFIG_USB_NET_CDC_MBIM CONFIG_USB_NET_QMI_WWAN
  CONFIG_USB_SERIAL CONFIG_USB_SERIAL_OPTION
  CONFIG_VIRTIO CONFIG_VIRTIO_PCI CONFIG_VIRTIO_BLK CONFIG_VIRTIO_NET CONFIG_DRM_VIRTIO_GPU
)
for option in "${hardware_support[@]}"; do
  grep -Eq "^${option}=(y|m)$" "$CONFIG_FILE" || {
    echo "Required general hardware support missing: $option" >&2
    exit 1
  }
done

echo "Percent generic amd64 hardware configuration is valid."
 "$CONFIG_FILE" || {
  echo "Btrfs filesystem support must be built in or available as a kernel module." >&2
  exit 1
}

grep -Eq '^CONFIG_LSM="[^"]*apparmor[^"]*"$' "$CONFIG_FILE" || {
  echo "AppArmor is missing from the enabled LSM order." >&2
  exit 1
}

grep -qx '# CONFIG_LOCALVERSION_AUTO is not set' "$CONFIG_FILE" || {
  echo "Automatic SCM local-version suffixes must be disabled." >&2
  exit 1
}

# x86-64 fixes the base page size in architecture headers rather than
# exposing CONFIG_PAGE_SIZE_4KB as a selectable Kconfig option.
grep -qx 'CONFIG_PAGE_SIZE_LESS_THAN_256KB=y' "$CONFIG_FILE" || {
  echo "Btrfs page-size guard is not enabled in the generated kernel config." >&2
  exit 1
}

modules=(
  CONFIG_SATA_AHCI=m CONFIG_BLK_DEV_SD=m CONFIG_NVME_CORE=m
  CONFIG_BLK_DEV_NVME=m CONFIG_USB_XHCI_HCD=m CONFIG_USB_STORAGE=m
  CONFIG_DRM=m CONFIG_DRM_I915=m CONFIG_DRM_RADEON=m
  CONFIG_DRM_AMDGPU=m CONFIG_DRM_NOUVEAU=m
  CONFIG_IWLWIFI=m CONFIG_IWLMVM=m
  CONFIG_ATH9K=m CONFIG_ATH9K_PCI=m CONFIG_ATH9K_HTC=m
  CONFIG_ATH10K=m CONFIG_ATH10K_PCI=m CONFIG_ATH10K_USB=m
  CONFIG_ATH11K=m CONFIG_ATH11K_PCI=m
  CONFIG_RTW88_8822BE=m CONFIG_RTW88_8822CE=m CONFIG_RTW88_8821CE=m
  CONFIG_RTW88_8822BU=m
  CONFIG_RTW89_8851BE=m CONFIG_RTW89_8852BE=m CONFIG_RTW89_8852CE=m
  CONFIG_MT7921E=m CONFIG_MT7921U=m CONFIG_MT7925E=m CONFIG_MT7925U=m
  CONFIG_BT_HCIUART=m CONFIG_BT_INTEL_PCIE=m CONFIG_BT_ATH3K=m
  CONFIG_SND_HDA_INTEL=m CONFIG_SND_HDA_ACPI=m CONFIG_SND_HDA_GENERIC=m
  CONFIG_SND_HDA_CODEC_REALTEK=m CONFIG_SND_HDA_CODEC_HDMI=m CONFIG_SND_USB_AUDIO=m
  CONFIG_E1000E=m CONFIG_IGC=m CONFIG_R8169=m
)
for option in "${modules[@]}"; do
  grep -qx "$option" "$CONFIG_FILE" || {
    echo "Required hardware module missing or wrong: $option" >&2
    exit 1
  }
done

# These drivers may be built-in or modules depending on upstream dependencies.
hardware_support=(
  CONFIG_I2C_CHARDEV CONFIG_I2C_I801 CONFIG_I2C_PIIX4
  CONFIG_HID_GENERIC CONFIG_HID_MULTITOUCH CONFIG_HID_WACOM
  CONFIG_INPUT_EVDEV CONFIG_I2C_HID CONFIG_I2C_HID_ACPI CONFIG_MOUSE_PS2
  CONFIG_MMC CONFIG_MMC_BLOCK CONFIG_MMC_SDHCI CONFIG_MMC_SDHCI_PCI CONFIG_MMC_SDHCI_ACPI
  CONFIG_VIDEO_DEV CONFIG_USB_VIDEO_CLASS
  CONFIG_THUNDERBOLT CONFIG_TYPEC CONFIG_TYPEC_UCSI
  CONFIG_WWAN CONFIG_USB_WDM CONFIG_USB_NET_CDC_MBIM CONFIG_USB_NET_QMI_WWAN
  CONFIG_USB_SERIAL CONFIG_USB_SERIAL_OPTION
  CONFIG_VIRTIO CONFIG_VIRTIO_PCI CONFIG_VIRTIO_BLK CONFIG_VIRTIO_NET CONFIG_DRM_VIRTIO_GPU
)
for option in "${hardware_support[@]}"; do
  grep -Eq "^${option}=(y|m)$" "$CONFIG_FILE" || {
    echo "Required general hardware support missing: $option" >&2
    exit 1
  }
done

echo "Percent generic amd64 hardware configuration is valid."
 "$CONFIG_FILE" || {
  echo "Btrfs filesystem support must be built in or available as a kernel module." >&2
  exit 1
}

grep -Eq '^CONFIG_LSM="[^"]*apparmor[^"]*"

grep -qx '# CONFIG_LOCALVERSION_AUTO is not set' "$CONFIG_FILE" || {
  echo "Automatic SCM local-version suffixes must be disabled." >&2
  exit 1
}

# x86-64 fixes the base page size in architecture headers rather than
# exposing CONFIG_PAGE_SIZE_4KB as a selectable Kconfig option.
grep -qx 'CONFIG_PAGE_SIZE_LESS_THAN_256KB=y' "$CONFIG_FILE" || {
  echo "Btrfs page-size guard is not enabled in the generated kernel config." >&2
  exit 1
}

modules=(
  CONFIG_SATA_AHCI=m CONFIG_BLK_DEV_SD=m CONFIG_NVME_CORE=m
  CONFIG_BLK_DEV_NVME=m CONFIG_USB_XHCI_HCD=m CONFIG_USB_STORAGE=m
  CONFIG_DRM=m CONFIG_DRM_I915=m CONFIG_DRM_RADEON=m
  CONFIG_DRM_AMDGPU=m CONFIG_DRM_NOUVEAU=m
  CONFIG_IWLWIFI=m CONFIG_IWLMVM=m
  CONFIG_ATH9K=m CONFIG_ATH9K_PCI=m CONFIG_ATH9K_HTC=m
  CONFIG_ATH10K=m CONFIG_ATH10K_PCI=m CONFIG_ATH10K_USB=m
  CONFIG_ATH11K=m CONFIG_ATH11K_PCI=m
  CONFIG_RTW88_8822BE=m CONFIG_RTW88_8822CE=m CONFIG_RTW88_8821CE=m
  CONFIG_RTW88_8822BU=m
  CONFIG_RTW89_8851BE=m CONFIG_RTW89_8852BE=m CONFIG_RTW89_8852CE=m
  CONFIG_MT7921E=m CONFIG_MT7921U=m CONFIG_MT7925E=m CONFIG_MT7925U=m
  CONFIG_BT_HCIUART=m CONFIG_BT_INTEL_PCIE=m CONFIG_BT_ATH3K=m
  CONFIG_SND_HDA_INTEL=m CONFIG_SND_HDA_ACPI=m CONFIG_SND_HDA_GENERIC=m
  CONFIG_SND_HDA_CODEC_REALTEK=m CONFIG_SND_HDA_CODEC_HDMI=m CONFIG_SND_USB_AUDIO=m
  CONFIG_E1000E=m CONFIG_IGC=m CONFIG_R8169=m
)
for option in "${modules[@]}"; do
  grep -qx "$option" "$CONFIG_FILE" || {
    echo "Required hardware module missing or wrong: $option" >&2
    exit 1
  }
done

# These drivers may be built-in or modules depending on upstream dependencies.
hardware_support=(
  CONFIG_I2C_CHARDEV CONFIG_I2C_I801 CONFIG_I2C_PIIX4
  CONFIG_HID_GENERIC CONFIG_HID_MULTITOUCH CONFIG_HID_WACOM
  CONFIG_INPUT_EVDEV CONFIG_I2C_HID CONFIG_I2C_HID_ACPI CONFIG_MOUSE_PS2
  CONFIG_MMC CONFIG_MMC_BLOCK CONFIG_MMC_SDHCI CONFIG_MMC_SDHCI_PCI CONFIG_MMC_SDHCI_ACPI
  CONFIG_VIDEO_DEV CONFIG_USB_VIDEO_CLASS
  CONFIG_THUNDERBOLT CONFIG_TYPEC CONFIG_TYPEC_UCSI
  CONFIG_WWAN CONFIG_USB_WDM CONFIG_USB_NET_CDC_MBIM CONFIG_USB_NET_QMI_WWAN
  CONFIG_USB_SERIAL CONFIG_USB_SERIAL_OPTION
  CONFIG_VIRTIO CONFIG_VIRTIO_PCI CONFIG_VIRTIO_BLK CONFIG_VIRTIO_NET CONFIG_DRM_VIRTIO_GPU
)
for option in "${hardware_support[@]}"; do
  grep -Eq "^${option}=(y|m)$" "$CONFIG_FILE" || {
    echo "Required general hardware support missing: $option" >&2
    exit 1
  }
done

echo "Percent generic amd64 hardware configuration is valid."
 "$CONFIG_FILE" || {
  echo "Btrfs filesystem support must be built in or available as a kernel module." >&2
  exit 1
}

grep -Eq '^CONFIG_LSM="[^"]*apparmor[^"]*"$' "$CONFIG_FILE" || {
  echo "AppArmor is missing from the enabled LSM order." >&2
  exit 1
}

grep -qx '# CONFIG_LOCALVERSION_AUTO is not set' "$CONFIG_FILE" || {
  echo "Automatic SCM local-version suffixes must be disabled." >&2
  exit 1
}

# x86-64 fixes the base page size in architecture headers rather than
# exposing CONFIG_PAGE_SIZE_4KB as a selectable Kconfig option.
grep -qx 'CONFIG_PAGE_SIZE_LESS_THAN_256KB=y' "$CONFIG_FILE" || {
  echo "Btrfs page-size guard is not enabled in the generated kernel config." >&2
  exit 1
}

modules=(
  CONFIG_SATA_AHCI=m CONFIG_BLK_DEV_SD=m CONFIG_NVME_CORE=m
  CONFIG_BLK_DEV_NVME=m CONFIG_USB_XHCI_HCD=m CONFIG_USB_STORAGE=m
  CONFIG_DRM=m CONFIG_DRM_I915=m CONFIG_DRM_RADEON=m
  CONFIG_DRM_AMDGPU=m CONFIG_DRM_NOUVEAU=m
  CONFIG_IWLWIFI=m CONFIG_IWLMVM=m
  CONFIG_ATH9K=m CONFIG_ATH9K_PCI=m CONFIG_ATH9K_HTC=m
  CONFIG_ATH10K=m CONFIG_ATH10K_PCI=m CONFIG_ATH10K_USB=m
  CONFIG_ATH11K=m CONFIG_ATH11K_PCI=m
  CONFIG_RTW88_8822BE=m CONFIG_RTW88_8822CE=m CONFIG_RTW88_8821CE=m
  CONFIG_RTW88_8822BU=m
  CONFIG_RTW89_8851BE=m CONFIG_RTW89_8852BE=m CONFIG_RTW89_8852CE=m
  CONFIG_MT7921E=m CONFIG_MT7921U=m CONFIG_MT7925E=m CONFIG_MT7925U=m
  CONFIG_BT_HCIUART=m CONFIG_BT_INTEL_PCIE=m CONFIG_BT_ATH3K=m
  CONFIG_SND_HDA_INTEL=m CONFIG_SND_HDA_ACPI=m CONFIG_SND_HDA_GENERIC=m
  CONFIG_SND_HDA_CODEC_REALTEK=m CONFIG_SND_HDA_CODEC_HDMI=m CONFIG_SND_USB_AUDIO=m
  CONFIG_E1000E=m CONFIG_IGC=m CONFIG_R8169=m
)
for option in "${modules[@]}"; do
  grep -qx "$option" "$CONFIG_FILE" || {
    echo "Required hardware module missing or wrong: $option" >&2
    exit 1
  }
done

# These drivers may be built-in or modules depending on upstream dependencies.
hardware_support=(
  CONFIG_I2C_CHARDEV CONFIG_I2C_I801 CONFIG_I2C_PIIX4
  CONFIG_HID_GENERIC CONFIG_HID_MULTITOUCH CONFIG_HID_WACOM
  CONFIG_INPUT_EVDEV CONFIG_I2C_HID CONFIG_I2C_HID_ACPI CONFIG_MOUSE_PS2
  CONFIG_MMC CONFIG_MMC_BLOCK CONFIG_MMC_SDHCI CONFIG_MMC_SDHCI_PCI CONFIG_MMC_SDHCI_ACPI
  CONFIG_VIDEO_DEV CONFIG_USB_VIDEO_CLASS
  CONFIG_THUNDERBOLT CONFIG_TYPEC CONFIG_TYPEC_UCSI
  CONFIG_WWAN CONFIG_USB_WDM CONFIG_USB_NET_CDC_MBIM CONFIG_USB_NET_QMI_WWAN
  CONFIG_USB_SERIAL CONFIG_USB_SERIAL_OPTION
  CONFIG_VIRTIO CONFIG_VIRTIO_PCI CONFIG_VIRTIO_BLK CONFIG_VIRTIO_NET CONFIG_DRM_VIRTIO_GPU
)
for option in "${hardware_support[@]}"; do
  grep -Eq "^${option}=(y|m)$" "$CONFIG_FILE" || {
    echo "Required general hardware support missing: $option" >&2
    exit 1
  }
done

echo "Percent generic amd64 hardware configuration is valid."
 "$CONFIG_FILE" || {
  echo "AppArmor is missing from the enabled LSM order." >&2
  exit 1
}

grep -qx '# CONFIG_LOCALVERSION_AUTO is not set' "$CONFIG_FILE" || {
  echo "Automatic SCM local-version suffixes must be disabled." >&2
  exit 1
}

# x86-64 fixes the base page size in architecture headers rather than
# exposing CONFIG_PAGE_SIZE_4KB as a selectable Kconfig option.
grep -qx 'CONFIG_PAGE_SIZE_LESS_THAN_256KB=y' "$CONFIG_FILE" || {
  echo "Btrfs page-size guard is not enabled in the generated kernel config." >&2
  exit 1
}

modules=(
  CONFIG_SATA_AHCI=m CONFIG_BLK_DEV_SD=m CONFIG_NVME_CORE=m
  CONFIG_BLK_DEV_NVME=m CONFIG_USB_XHCI_HCD=m CONFIG_USB_STORAGE=m
  CONFIG_DRM=m CONFIG_DRM_I915=m CONFIG_DRM_RADEON=m
  CONFIG_DRM_AMDGPU=m CONFIG_DRM_NOUVEAU=m
  CONFIG_IWLWIFI=m CONFIG_IWLMVM=m
  CONFIG_ATH9K=m CONFIG_ATH9K_PCI=m CONFIG_ATH9K_HTC=m
  CONFIG_ATH10K=m CONFIG_ATH10K_PCI=m CONFIG_ATH10K_USB=m
  CONFIG_ATH11K=m CONFIG_ATH11K_PCI=m
  CONFIG_RTW88_8822BE=m CONFIG_RTW88_8822CE=m CONFIG_RTW88_8821CE=m
  CONFIG_RTW88_8822BU=m
  CONFIG_RTW89_8851BE=m CONFIG_RTW89_8852BE=m CONFIG_RTW89_8852CE=m
  CONFIG_MT7921E=m CONFIG_MT7921U=m CONFIG_MT7925E=m CONFIG_MT7925U=m
  CONFIG_BT_HCIUART=m CONFIG_BT_INTEL_PCIE=m CONFIG_BT_ATH3K=m
  CONFIG_SND_HDA_INTEL=m CONFIG_SND_HDA_ACPI=m CONFIG_SND_HDA_GENERIC=m
  CONFIG_SND_HDA_CODEC_REALTEK=m CONFIG_SND_HDA_CODEC_HDMI=m CONFIG_SND_USB_AUDIO=m
  CONFIG_E1000E=m CONFIG_IGC=m CONFIG_R8169=m
)
for option in "${modules[@]}"; do
  grep -qx "$option" "$CONFIG_FILE" || {
    echo "Required hardware module missing or wrong: $option" >&2
    exit 1
  }
done

# These drivers may be built-in or modules depending on upstream dependencies.
hardware_support=(
  CONFIG_I2C_CHARDEV CONFIG_I2C_I801 CONFIG_I2C_PIIX4
  CONFIG_HID_GENERIC CONFIG_HID_MULTITOUCH CONFIG_HID_WACOM
  CONFIG_INPUT_EVDEV CONFIG_I2C_HID CONFIG_I2C_HID_ACPI CONFIG_MOUSE_PS2
  CONFIG_MMC CONFIG_MMC_BLOCK CONFIG_MMC_SDHCI CONFIG_MMC_SDHCI_PCI CONFIG_MMC_SDHCI_ACPI
  CONFIG_VIDEO_DEV CONFIG_USB_VIDEO_CLASS
  CONFIG_THUNDERBOLT CONFIG_TYPEC CONFIG_TYPEC_UCSI
  CONFIG_WWAN CONFIG_USB_WDM CONFIG_USB_NET_CDC_MBIM CONFIG_USB_NET_QMI_WWAN
  CONFIG_USB_SERIAL CONFIG_USB_SERIAL_OPTION
  CONFIG_VIRTIO CONFIG_VIRTIO_PCI CONFIG_VIRTIO_BLK CONFIG_VIRTIO_NET CONFIG_DRM_VIRTIO_GPU
)
for option in "${hardware_support[@]}"; do
  grep -Eq "^${option}=(y|m)$" "$CONFIG_FILE" || {
    echo "Required general hardware support missing: $option" >&2
    exit 1
  }
done

echo "Percent generic amd64 hardware configuration is valid."
 "$CONFIG_FILE" || {
  echo "Btrfs filesystem support must be built in or available as a kernel module." >&2
  exit 1
}

grep -Eq '^CONFIG_LSM="[^"]*apparmor[^"]*"$' "$CONFIG_FILE" || {
  echo "AppArmor is missing from the enabled LSM order." >&2
  exit 1
}

grep -qx '# CONFIG_LOCALVERSION_AUTO is not set' "$CONFIG_FILE" || {
  echo "Automatic SCM local-version suffixes must be disabled." >&2
  exit 1
}

# x86-64 fixes the base page size in architecture headers rather than
# exposing CONFIG_PAGE_SIZE_4KB as a selectable Kconfig option.
grep -qx 'CONFIG_PAGE_SIZE_LESS_THAN_256KB=y' "$CONFIG_FILE" || {
  echo "Btrfs page-size guard is not enabled in the generated kernel config." >&2
  exit 1
}

modules=(
  CONFIG_SATA_AHCI=m CONFIG_BLK_DEV_SD=m CONFIG_NVME_CORE=m
  CONFIG_BLK_DEV_NVME=m CONFIG_USB_XHCI_HCD=m CONFIG_USB_STORAGE=m
  CONFIG_DRM=m CONFIG_DRM_I915=m CONFIG_DRM_RADEON=m
  CONFIG_DRM_AMDGPU=m CONFIG_DRM_NOUVEAU=m
  CONFIG_IWLWIFI=m CONFIG_IWLMVM=m
  CONFIG_ATH9K=m CONFIG_ATH9K_PCI=m CONFIG_ATH9K_HTC=m
  CONFIG_ATH10K=m CONFIG_ATH10K_PCI=m CONFIG_ATH10K_USB=m
  CONFIG_ATH11K=m CONFIG_ATH11K_PCI=m
  CONFIG_RTW88_8822BE=m CONFIG_RTW88_8822CE=m CONFIG_RTW88_8821CE=m
  CONFIG_RTW88_8822BU=m
  CONFIG_RTW89_8851BE=m CONFIG_RTW89_8852BE=m CONFIG_RTW89_8852CE=m
  CONFIG_MT7921E=m CONFIG_MT7921U=m CONFIG_MT7925E=m CONFIG_MT7925U=m
  CONFIG_BT_HCIUART=m CONFIG_BT_INTEL_PCIE=m CONFIG_BT_ATH3K=m
  CONFIG_SND_HDA_INTEL=m CONFIG_SND_HDA_ACPI=m CONFIG_SND_HDA_GENERIC=m
  CONFIG_SND_HDA_CODEC_REALTEK=m CONFIG_SND_HDA_CODEC_HDMI=m CONFIG_SND_USB_AUDIO=m
  CONFIG_E1000E=m CONFIG_IGC=m CONFIG_R8169=m
)
for option in "${modules[@]}"; do
  grep -qx "$option" "$CONFIG_FILE" || {
    echo "Required hardware module missing or wrong: $option" >&2
    exit 1
  }
done

# These drivers may be built-in or modules depending on upstream dependencies.
hardware_support=(
  CONFIG_I2C_CHARDEV CONFIG_I2C_I801 CONFIG_I2C_PIIX4
  CONFIG_HID_GENERIC CONFIG_HID_MULTITOUCH CONFIG_HID_WACOM
  CONFIG_INPUT_EVDEV CONFIG_I2C_HID CONFIG_I2C_HID_ACPI CONFIG_MOUSE_PS2
  CONFIG_MMC CONFIG_MMC_BLOCK CONFIG_MMC_SDHCI CONFIG_MMC_SDHCI_PCI CONFIG_MMC_SDHCI_ACPI
  CONFIG_VIDEO_DEV CONFIG_USB_VIDEO_CLASS
  CONFIG_THUNDERBOLT CONFIG_TYPEC CONFIG_TYPEC_UCSI
  CONFIG_WWAN CONFIG_USB_WDM CONFIG_USB_NET_CDC_MBIM CONFIG_USB_NET_QMI_WWAN
  CONFIG_USB_SERIAL CONFIG_USB_SERIAL_OPTION
  CONFIG_VIRTIO CONFIG_VIRTIO_PCI CONFIG_VIRTIO_BLK CONFIG_VIRTIO_NET CONFIG_DRM_VIRTIO_GPU
)
for option in "${hardware_support[@]}"; do
  grep -Eq "^${option}=(y|m)$" "$CONFIG_FILE" || {
    echo "Required general hardware support missing: $option" >&2
    exit 1
  }
done

echo "Percent generic amd64 hardware configuration is valid."
