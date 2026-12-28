#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/kernel.conf"

WORK_DIR="${ROOT_DIR}/build/kernel"
SOURCE_DIR="${WORK_DIR}/linux"
OUT_DIR="${ROOT_DIR}/build/kernel-packages"
JOBS="${PERCENT_KERNEL_JOBS:-2}"
TAG="v${PERCENT_KERNEL_VERSION}.${PERCENT_KERNEL_PATCHLEVEL:-11}"

for cmd in git make gcc bc bison flex openssl pahole dpkg-buildpackage dpkg-deb; do
  command -v "$cmd" >/dev/null || { echo "Missing build dependency: $cmd" >&2; exit 1; }
done

mkdir -p "$WORK_DIR"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
find "$WORK_DIR" -maxdepth 1 -type f -name '*.deb' -delete
if [[ ! -d "$SOURCE_DIR/.git" ]]; then
  git clone --filter=blob:none --no-checkout https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git "$SOURCE_DIR"
fi

git -C "$SOURCE_DIR" fetch --depth=1 origin "refs/tags/$TAG:refs/tags/$TAG"
git -C "$SOURCE_DIR" checkout --detach "$TAG"

make -C "$SOURCE_DIR" mrproper
make -C "$SOURCE_DIR" x86_64_defconfig

# Keep the initial profile broadly compatible; storage and common laptop buses
# are built as modules where practical. Hardware-specific tuning comes later.
"$SOURCE_DIR/scripts/config" --file "$SOURCE_DIR/.config" \
  --set-str LOCALVERSION "-percent" \
  --enable LOCALVERSION_AUTO \
  --enable MODULES \
  --enable EFI \
  --enable EFI_STUB \
  --enable DEVTMPFS \
  --enable DEVTMPFS_MOUNT \
  --enable BLK_DEV_INITRD \
  --enable BTRFS_FS \
  --enable EXT4_FS \
  --enable VFAT_FS \
  --enable XFS_FS \
  --enable NVME_CORE \
  --enable BLK_DEV_NVME \
  --enable SATA_AHCI \
  --enable USB \
  --enable USB_XHCI_HCD \
  --enable WLAN \
  --enable CFG80211 \
  --enable MAC80211 \
  --enable FIRMWARE_IN_KERNEL \
  --enable IKCONFIG \
  --enable IKCONFIG_PROC
make -C "$SOURCE_DIR" olddefconfig

# Fail closed if a required generic-kernel option was renamed, dropped, or
# silently ignored by Kconfig. Keep the profile on baseline x86-64.
required_config=(
  CONFIG_64BIT=y
  CONFIG_X86_64=y
  CONFIG_MODULES=y
  CONFIG_BLK_DEV_INITRD=y
  CONFIG_DEVTMPFS=y
  CONFIG_FW_LOADER=y
  CONFIG_BTRFS_FS=y
  CONFIG_EXT4_FS=y
  CONFIG_EFI_STUB=y
)
for option in "${required_config[@]}"; do
  if ! grep -qx "$option" "$SOURCE_DIR/.config"; then
    echo "Required kernel configuration is missing: $option" >&2
    exit 1
  fi
done

make -C "$SOURCE_DIR" -j"$JOBS" bindeb-pkg LOCALVERSION=-percent KDEB_PKGVERSION="${PERCENT_KERNEL_VERSION}.${PERCENT_KERNEL_PATCHLEVEL:-11}-percent1"

find "$WORK_DIR" -maxdepth 1 -type f -name '*.deb' -exec cp -f {} "$OUT_DIR/" \;
shopt -s nullglob
packages=("$OUT_DIR"/*.deb)
(("${#packages[@]}" > 0)) || { echo "Kernel build produced no Debian packages." >&2; exit 1; }

(
  cd "$OUT_DIR"
  sha256sum ./*.deb > SHA256SUMS
  for package in ./*.deb; do
    echo "Inspecting $package"
    dpkg-deb --info "$package" >/dev/null
    dpkg-deb -f "$package" Package Version Architecture
  done
  {
    printf 'kernel_version=%s.%s\\n' "$PERCENT_KERNEL_VERSION" "${PERCENT_KERNEL_PATCHLEVEL:-11}"
    printf 'source_tag=%s\\n' "$TAG"
    printf 'architecture=amd64\\n'
    printf 'profile=generic-baseline-x86-64\\n'
  } > BUILD-INFO
)
echo "Percent kernel Debian packages are in: $OUT_DIR"
