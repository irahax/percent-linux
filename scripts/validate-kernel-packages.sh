#!/usr/bin/env bash
set -Eeuo pipefail

PACKAGE_DIR="${1:-build/kernel-packages}"
EXPECTED_VERSION="${2:-7.3.11-percent1}"
EXPECTED_KERNEL_RELEASE="${3:-7.3.11-percent}"
[[ -d "$PACKAGE_DIR" ]] || { echo "Package directory not found: $PACKAGE_DIR" >&2; exit 2; }

shopt -s nullglob
packages=("$PACKAGE_DIR"/*.deb)
(("${#packages[@]}" > 0)) || { echo "No kernel Debian packages found." >&2; exit 1; }

image_package=""
for package in "${packages[@]}"; do
  name="$(dpkg-deb -f "$package" Package)"
  version="$(dpkg-deb -f "$package" Version)"
  arch="$(dpkg-deb -f "$package" Architecture)"
  [[ "$version" == "$EXPECTED_VERSION" ]] || { echo "Unexpected package version: $name $version" >&2; exit 1; }
  [[ "$arch" == "amd64" ]] || { echo "Unexpected package architecture: $name $arch" >&2; exit 1; }
  if [[ "$name" == linux-image-*percent* ]]; then image_package="$package"; fi
done

[[ -n "$image_package" ]] || { echo "No Percent linux-image package was produced." >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
dpkg-deb -x "$image_package" "$tmp/root"

kernel_image="$tmp/root/boot/vmlinuz-$EXPECTED_KERNEL_RELEASE"
[[ -s "$kernel_image" ]] || {
  echo "Expected kernel image is missing: vmlinuz-$EXPECTED_KERNEL_RELEASE (possible duplicated localversion suffix)." >&2
  exit 1
}

module_dir="$tmp/root/lib/modules/$EXPECTED_KERNEL_RELEASE"
[[ -d "$module_dir" ]] || {
  echo "Expected module directory is missing: $EXPECTED_KERNEL_RELEASE" >&2
  exit 1
}
find "$module_dir" -type f -name '*.ko*' -print -quit | grep -q . || {
  echo "No loadable kernel modules found." >&2
  exit 1
}

config_file="$tmp/root/boot/config-$EXPECTED_KERNEL_RELEASE"
[[ -s "$config_file" ]] || { echo "Installed kernel config is missing from package." >&2; exit 1; }
for option in \
  'CONFIG_BTRFS_FS=y' \
  'CONFIG_EXT4_FS=y' \
  'CONFIG_PSI=y' \
  'CONFIG_ZRAM=m' \
  'CONFIG_LOCALVERSION="-percent"' \
  'CONFIG_CFG80211=m' \
  'CONFIG_MAC80211=m' \
  'CONFIG_DRM_AMDGPU=m' \
  'CONFIG_DRM_RADEON=m' \
  'CONFIG_DRM_I915=m' \
  'CONFIG_DM_CRYPT=m' \
  'CONFIG_SECURITY=y' \
  'CONFIG_SECURITY_APPARMOR=y' \
  'CONFIG_DEFAULT_SECURITY_APPARMOR=y' \
  'CONFIG_BT=y' \
  'CONFIG_BT_HCIBTUSB=y' \
  'CONFIG_SND_HDA_INTEL=m' \
  'CONFIG_SND_USB_AUDIO=m'; do
  grep -Fqx "$option" "$config_file" || {
    echo "Packaged kernel config is missing: $option" >&2
    exit 1
  }
done

module_patterns=(
grep -Eq '^CONFIG_LSM="[^"]*apparmor[^"]*"
  'iwlwifi.ko*'
  'ath9k.ko*'
  'rtw88_8822be.ko*'
  'rtw89_8852be.ko*'
  'mt7921e.ko*'
  'i915.ko*'
  'radeon.ko*'
  'amdgpu.ko*'
  'nouveau.ko*'
  'dm-crypt.ko*'
  'hci_uart.ko*'
  'btintel_pcie.ko*'
  'ath3k.ko*'
  'snd-hda-intel.ko*'
  'snd-hda-codec-realtek.ko*'
  'snd-hda-codec-hdmi.ko*'
  'snd-usb-audio.ko*'
)
for pattern in "${module_patterns[@]}"; do
  if ! find "$module_dir" -type f -name "$pattern" -print -quit | grep -q .; then
    echo "Expected hardware/crypto module is missing from the package: $pattern" >&2
    exit 1
  fi
done

echo "Kernel Debian packages, exact release string, image, hardware modules, dm-crypt and embedded config are valid."
 "$config_file" || {
  echo "AppArmor is not present in the packaged kernel LSM order." >&2
  exit 1
}

  'iwlwifi.ko*'
  'ath9k.ko*'
  'rtw88_8822be.ko*'
  'rtw89_8852be.ko*'
  'mt7921e.ko*'
  'i915.ko*'
  'radeon.ko*'
  'amdgpu.ko*'
  'nouveau.ko*'
  'dm-crypt.ko*'
)
for pattern in "${module_patterns[@]}"; do
  if ! find "$module_dir" -type f -name "$pattern" -print -quit | grep -q .; then
    echo "Expected hardware/crypto module is missing from the package: $pattern" >&2
    exit 1
  fi
done

echo "Kernel Debian packages, exact release string, image, hardware modules, dm-crypt and embedded config are valid."
