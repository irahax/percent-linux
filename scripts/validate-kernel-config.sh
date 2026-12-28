#!/usr/bin/env bash
set -Eeuo pipefail

CONFIG_FILE="${1:-}"
if [[ -z "$CONFIG_FILE" || ! -s "$CONFIG_FILE" ]]; then
  echo "Usage: $0 PATH_TO_KERNEL_DOT_CONFIG" >&2
  exit 2
fi

required=(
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
  CONFIG_ZRAM=m
  CONFIG_ZSMALLOC=m
)

for option in "${required[@]}"; do
  if ! grep -qx "$option" "$CONFIG_FILE"; then
    echo "Required Percent kernel option is missing or has the wrong value: $option" >&2
    exit 1
  fi
done

echo "Percent generic kernel configuration is valid."
