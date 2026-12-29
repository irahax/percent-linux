#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
VALIDATOR="$ROOT_DIR/scripts/validate-kernel-config.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
BASE_CONFIG="$TMP_DIR/base.config"
CONFIG="$TMP_DIR/.config"

cat > "$BASE_CONFIG" <<'EOF'
CONFIG_64BIT=y
CONFIG_X86_64=y
CONFIG_MODULES=y
CONFIG_PAGE_SIZE_4KB=y
CONFIG_PAGE_SIZE_LESS_THAN_256KB=y
CONFIG_BLK_DEV_INITRD=y
CONFIG_DEVTMPFS=y
CONFIG_FW_LOADER=y
CONFIG_BTRFS_FS=y
CONFIG_EXT4_FS=y
CONFIG_EFI_STUB=y
CONFIG_PSI=y
CONFIG_CGROUPS=y
CONFIG_MEMCG=y
CONFIG_ACPI=y
CONFIG_ACPI_AC=y
CONFIG_ACPI_BATTERY=y
CONFIG_ACPI_BUTTON=y
CONFIG_CPU_FREQ=y
CONFIG_CPU_IDLE=y
CONFIG_THERMAL=y
CONFIG_SECURITY=y
CONFIG_SECURITY_APPARMOR=y
CONFIG_DEFAULT_SECURITY_APPARMOR=y
CONFIG_LSM="landlock,lockdown,yama,loadpin,safesetid,apparmor,selinux,smack,tomoyo,ipe,bpf"
CONFIG_SECURITY_DMESG_RESTRICT=y
CONFIG_BT=y
CONFIG_BT_BREDR=y
CONFIG_BT_LE=y
CONFIG_BT_HCIBTUSB=y
CONFIG_SOUND=y
CONFIG_SND=m
CONFIG_ATA=y
CONFIG_SCSI=y
CONFIG_USB=y
CONFIG_SERIAL_8250=y
CONFIG_SERIAL_8250_CONSOLE=y
CONFIG_ZRAM=m
CONFIG_ZSMALLOC=m
CONFIG_LOCALVERSION="-percent"
# CONFIG_LOCALVERSION_AUTO is not set
CONFIG_RFKILL=y
CONFIG_WLAN=y
CONFIG_CFG80211=m
CONFIG_MAC80211=m
CONFIG_BLK_DEV_DM=m
CONFIG_DM_CRYPT=m
CONFIG_SATA_AHCI=m
CONFIG_BLK_DEV_SD=m
CONFIG_NVME_CORE=m
CONFIG_BLK_DEV_NVME=m
CONFIG_USB_XHCI_HCD=m
CONFIG_USB_STORAGE=m
CONFIG_DRM=m
CONFIG_DRM_I915=m
CONFIG_DRM_RADEON=m
CONFIG_DRM_AMDGPU=m
CONFIG_DRM_NOUVEAU=m
CONFIG_IWLWIFI=m
CONFIG_IWLMVM=m
CONFIG_BRCMFMAC=m
CONFIG_BRCMFMAC_SDIO=y
CONFIG_BRCMFMAC_USB=y
CONFIG_BRCMFMAC_PCIE=y
CONFIG_BRCMSMAC=m
CONFIG_ATH9K=m
CONFIG_ATH9K_PCI=y
CONFIG_ATH9K_HTC=m
CONFIG_ATH10K=m
CONFIG_ATH10K_PCI=m
CONFIG_ATH10K_USB=m
CONFIG_ATH11K=m
CONFIG_ATH11K_PCI=m
CONFIG_RTW88_8822BE=m
CONFIG_RTW88_8822CE=m
CONFIG_RTW88_8821CE=m
CONFIG_RTW88_8822BU=m
CONFIG_RTW89_8851BE=m
CONFIG_RTW89_8852BE=m
CONFIG_RTW89_8852CE=m
CONFIG_MT7921E=m
CONFIG_MT7921U=m
CONFIG_MT7925E=m
CONFIG_MT7925U=m
CONFIG_BT_HCIUART=m
CONFIG_BT_INTEL_PCIE=m
CONFIG_BT_ATH3K=m
CONFIG_SND_HDA_INTEL=m
CONFIG_SND_HDA_ACPI=m
CONFIG_SND_HDA_GENERIC=m
CONFIG_SND_HDA_CODEC_REALTEK=m
CONFIG_SND_HDA_CODEC_HDMI=m
CONFIG_SND_USB_AUDIO=m
CONFIG_E1000E=m
CONFIG_IGC=m
CONFIG_R8169=m
CONFIG_I2C=y
CONFIG_I2C_CHARDEV=m
CONFIG_I2C_I801=m
CONFIG_I2C_PIIX4=m
CONFIG_HID=y
CONFIG_HID_GENERIC=m
CONFIG_HID_MULTITOUCH=m
CONFIG_HID_WACOM=m
CONFIG_INPUT=y
CONFIG_INPUT_EVDEV=m
CONFIG_I2C_HID=m
CONFIG_I2C_HID_ACPI=m
CONFIG_MOUSE_PS2=m
CONFIG_MMC=m
CONFIG_MMC_BLOCK=m
CONFIG_MMC_SDHCI=m
CONFIG_MMC_SDHCI_PCI=m
CONFIG_MMC_SDHCI_ACPI=m
CONFIG_MEDIA_SUPPORT=y
CONFIG_MEDIA_CAMERA_SUPPORT=y
CONFIG_MEDIA_USB_SUPPORT=y
CONFIG_VIDEO_DEV=m
CONFIG_USB_VIDEO_CLASS=m
CONFIG_USB4=m
CONFIG_TYPEC=m
CONFIG_TYPEC_UCSI=m
CONFIG_WWAN=m
CONFIG_USB_WDM=m
CONFIG_USB_NET_CDC_MBIM=m
CONFIG_USB_NET_QMI_WWAN=m
CONFIG_USB_SERIAL=m
CONFIG_USB_SERIAL_OPTION=m
CONFIG_VIRTIO=m
CONFIG_VIRTIO_PCI=m
CONFIG_VIRTIO_BLK=m
CONFIG_VIRTIO_NET=m
CONFIG_DRM_VIRTIO_GPU=m
EOF

echo "Test 1/18: accept a complete generic amd64 profile"
cp "$BASE_CONFIG" "$CONFIG"
bash "$VALIDATOR" "$CONFIG"

echo "Test 2/18: reject missing Btrfs filesystem support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/^CONFIG_BTRFS_FS=/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing Btrfs support was accepted." >&2
  exit 1
fi

echo "Test 3/18: reject Btrfs as a module instead of built-in"
cp "$BASE_CONFIG" "$CONFIG"
sed -i 's/^CONFIG_BTRFS_FS=y$/CONFIG_BTRFS_FS=m/' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Btrfs as a module was accepted for a root filesystem." >&2
  exit 1
fi

echo "Test 4/18: reject a missing Btrfs page-size guard"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_PAGE_SIZE_LESS_THAN_256KB=y/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing Btrfs page-size guard was accepted." >&2
  exit 1
fi

echo "Test 5/18: reject missing Wi-Fi stack support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_CFG80211=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing cfg80211 was accepted." >&2
  exit 1
fi

echo "Test 6/18: reject missing AMD GPU support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_DRM_AMDGPU=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing AMDGPU was accepted." >&2
  exit 1
fi

echo "Test 7/18: reject missing dm-crypt support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_DM_CRYPT=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing dm-crypt was accepted." >&2
  exit 1
fi

echo "Test 8/18: reject a missing storage-controller module"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_SATA_AHCI=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing AHCI support was accepted." >&2
  exit 1
fi

echo "Test 9/18: reject unexpected built-in ZRAM"
cp "$BASE_CONFIG" "$CONFIG"
sed -i 's/CONFIG_ZRAM=m/CONFIG_ZRAM=y/' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Unexpected built-in ZRAM was accepted." >&2
  exit 1
fi

echo "Test 10/18: reject a kernel without AppArmor"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_SECURITY_APPARMOR=y/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing AppArmor support was accepted." >&2
  exit 1
fi

echo "Test 11/18: reject a kernel without Bluetooth USB support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_BT_HCIBTUSB=y/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing Bluetooth USB support was accepted." >&2
  exit 1
fi

echo "Test 12/18: reject a kernel without HDA audio support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_SND_HDA_INTEL=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing HDA audio support was accepted." >&2
  exit 1
fi

echo "Test 13/18: reject missing laptop HID multitouch support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_HID_MULTITOUCH=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing HID multitouch support was accepted." >&2
  exit 1
fi

echo "Test 14/18: reject missing USB webcam support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_USB_VIDEO_CLASS=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing USB video class support was accepted." >&2
  exit 1
fi

echo "Test 15/18: reject missing USB4 support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_USB4=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing Thunderbolt support was accepted." >&2
  exit 1
fi

echo "Test 16/18: reject missing SD/MMC card-reader support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_MMC_SDHCI_PCI=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing SD/MMC PCI support was accepted." >&2
  exit 1
fi

echo "Test 17/18: reject missing Broadcom FullMAC support"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/CONFIG_BRCMFMAC=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing Broadcom FullMAC support was accepted." >&2
  exit 1
fi

echo "Test 18/18: reject invalid tristate value for bool ATH9K_PCI"
cp "$BASE_CONFIG" "$CONFIG"
sed -i 's/^CONFIG_ATH9K_PCI=y$/CONFIG_ATH9K_PCI=m/' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Invalid tristate value for ATH9K_PCI was accepted." >&2
  exit 1
fi

echo "Test 19/19: reject missing explicit x86 4 KiB page-size selection"
cp "$BASE_CONFIG" "$CONFIG"
sed -i '/^CONFIG_PAGE_SIZE_4KB=y$/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Missing x86 4 KiB page-size selection was accepted." >&2
  exit 1
fi

echo "All kernel configuration tests passed."
