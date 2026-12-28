#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
VALIDATOR="$ROOT_DIR/scripts/validate-kernel-config.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
CONFIG="$TMP_DIR/.config"

cat > "$CONFIG" <<'EOF'
CONFIG_64BIT=y
CONFIG_X86_64=y
CONFIG_MODULES=y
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
CONFIG_CPU_FREQ=y
CONFIG_CPU_IDLE=y
CONFIG_THERMAL=y
CONFIG_ATA=y
CONFIG_SCSI=y
CONFIG_USB=y
CONFIG_ZRAM=m
CONFIG_ZSMALLOC=m
CONFIG_SATA_AHCI=m
CONFIG_BLK_DEV_SD=m
CONFIG_NVME_CORE=m
CONFIG_BLK_DEV_NVME=m
CONFIG_USB_XHCI_HCD=m
CONFIG_USB_STORAGE=m
CONFIG_DRM=m
CONFIG_DRM_I915=m
CONFIG_DRM_RADEON=m
EOF

echo "Test 1/4: accept a complete generic profile"
bash "$VALIDATOR" "$CONFIG"

echo "Test 2/4: reject a missing boot-critical filesystem"
sed -i '/CONFIG_BTRFS_FS=y/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Validator accepted a config without built-in Btrfs." >&2
  exit 1
fi

echo "Test 3/4: reject a missing hardware module"
sed -i '/CONFIG_SATA_AHCI=m/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Validator accepted a config without AHCI support." >&2
  exit 1
fi

echo "Test 4/4: reject an unexpected built-in ZRAM setting"
sed -i 's/CONFIG_ZRAM=m/CONFIG_ZRAM=y/' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Validator accepted an unexpected ZRAM linkage mode." >&2
  exit 1
fi

echo "All kernel configuration tests passed."
