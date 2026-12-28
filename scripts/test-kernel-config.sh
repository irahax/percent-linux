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
CONFIG_ZRAM=m
CONFIG_ZSMALLOC=m
EOF

echo "Test 1/3: accept the supported generic profile"
bash "$VALIDATOR" "$CONFIG"

echo "Test 2/3: reject a missing safety-critical option"
sed -i '/CONFIG_FW_LOADER=y/d' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Validator accepted a config without firmware loader support." >&2
  exit 1
fi

echo "Test 3/3: reject an unexpected built-in ZRAM setting"
sed -i 's/CONFIG_ZRAM=m/CONFIG_ZRAM=y/' "$CONFIG"
if bash "$VALIDATOR" "$CONFIG" >/dev/null 2>&1; then
  echo "Validator accepted an unexpected ZRAM linkage mode." >&2
  exit 1
fi

echo "All kernel configuration tests passed."
